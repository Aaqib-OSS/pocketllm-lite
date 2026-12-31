package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"runtime"
	"strings"
	"sync"
	"time"
)

const (
	agentReplayMaxFrames = 2000
	agentReplayMaxBytes  = 8 * 1024 * 1024
	agentMaxLineBytes    = 16 * 1024 * 1024
)

type AgentDescriptor struct {
	ID              string   `json:"id"`
	Name            string   `json:"name"`
	Protocol        string   `json:"protocol"` // "acp" | "pi_rpc" | "codex_app_server" | "claude_stream_json"
	Installed       bool     `json:"installed"`
	Version         string   `json:"version,omitempty"`
	State           string   `json:"state"`   // "ready" | "sign_in_required" | "api_key_required" | "runtime_error" | "not_installed" | "unsupported_arch"
	Runtime         string   `json:"runtime"` // "native" | "proot_debian" | "proot_ubuntu" | "avf_linux" | "unavailable"
	Arch            string   `json:"arch"`
	SupportedOnArch bool     `json:"supportedOnArch"`
	InstallPath     string   `json:"installPath,omitempty"`
	Diagnostic      string   `json:"diagnostic,omitempty"`
	InstallCommand  string   `json:"installCommand"`
	SignInCommand   string   `json:"signInCommand"`
	TelemetryNote   string   `json:"telemetryNote"`
	DocsURL         string   `json:"docsUrl"`
	PrivacyURL      string   `json:"privacyUrl"`
	AllowedHosts    []string `json:"allowedHosts,omitempty"`
}

type agentAllowSpec struct {
	id             string
	name           string
	protocol       string
	binary         string
	args           []string
	versionArgs    []string
	requires64Bit  bool
	requiresGlibc  bool
	requiresAPIKey string   // e.g., ANTHROPIC_API_KEY for Claude Agent; a sign-in (statusArgs / credDirRel) also counts
	credDirRel     string   // checked ONLY with os.Stat (never opened/read)
	credMinBytes   int64    // credDirRel must be a file larger than this (an empty "{}" is not a sign-in)
	statusArgs     []string // optional native command that exits 0 only when signed in
	altCredRels    []string // optional additional paths checked ONLY with os.Stat
	authEnvVars    []string // optional env vars whose non-empty presence indicates auth
	forcedEnv      []string
	installCommand string
	signInCommand  string
	telemetryNote  string
	docsURL        string
	privacyURL     string
	allowedHosts   []string
}

var validAgentModelArg = regexp.MustCompile(`^[a-zA-Z0-9._:/-]{1,120}$`)

// Fixed, compile-time allow-list. The app sends only an agent ID — NEVER a
// command line — and NO skip-permissions flags are ever passed.
var allowedAgentSpecs = []agentAllowSpec{
	{
		id:            "agy",
		name:          "Antigravity",
		protocol:      "acp",
		binary:        "agy",
		args:          []string{"acp", "--disable-telemetry"},
		versionArgs:   []string{"--version"},
		requires64Bit: true,
		// agy creates ~/.gemini/antigravity-cli on first start, signed in or
		// not, so its own status command is the source of truth.
		credDirRel:     filepath.Join(".gemini", "antigravity-cli"),
		statusArgs:     []string{"login", "--status"},
		authEnvVars:    []string{"GEMINI_API_KEY"},
		installCommand: "curl -fsSL https://antigravity.google/cli/install.sh | bash",
		signInCommand:  "agy login",
		telemetryNote:  "Blorple starts agy with --disable-telemetry. Prompts and code are sent to Google under Antigravity terms.",
		docsURL:        "https://www.blorple.app/blog/mobile-coding-agents-setup#agy",
		privacyURL:     "https://antigravity.google/terms",
		allowedHosts: []string{
			"generativelanguage.googleapis.com",
			"cloudcode-pa.googleapis.com",
			"oauth2.googleapis.com",
			"accounts.google.com",
			"antigravity.google",
		},
	},
	{
		id:             "opencode",
		name:           "OpenCode",
		protocol:       "acp",
		binary:         "opencode",
		args:           []string{"acp"},
		versionArgs:    []string{"--version"},
		requires64Bit:  true,
		requiresGlibc:  true,
		credDirRel:     filepath.Join(".local", "share", "opencode", "auth.json"),
		altCredRels:    []string{filepath.Join(".config", "opencode", "opencode.json")},
		authEnvVars:    []string{"OPENCODE_API_KEY", "ANTHROPIC_API_KEY", "OPENAI_API_KEY", "GEMINI_API_KEY", "GROQ_API_KEY", "OPENROUTER_API_KEY"},
		installCommand: "curl -fsSL https://opencode.ai/install | bash",
		signInCommand:  "opencode auth login",
		telemetryNote:  "OpenCode supports 75+ providers (including Groq, OpenRouter, Anthropic, OpenAI, Gemini, and Ollama). Prompts go to whichever provider you configure.",
		docsURL:        "https://www.blorple.app/blog/mobile-coding-agents-setup#opencode",
		privacyURL:     "https://opencode.ai/docs",
		allowedHosts:   nil, // multi-provider inside OpenCode
	},
	{
		id:             "gemini",
		name:           "Gemini CLI",
		protocol:       "acp",
		binary:         "gemini",
		args:           []string{"--experimental-acp"},
		versionArgs:    []string{"--version"},
		requires64Bit:  false,
		credDirRel:     filepath.Join(".gemini", "oauth_creds.json"),
		altCredRels:    []string{filepath.Join(".gemini", "google_accounts.json")},
		authEnvVars:    []string{"GEMINI_API_KEY", "GOOGLE_API_KEY"},
		forcedEnv:      []string{"GEMINI_CLI_TELEMETRY_ENABLED=false"},
		installCommand: "pkg install -y nodejs git && npm install -g @google/gemini-cli",
		signInCommand:  "gemini",
		telemetryNote:  "GEMINI_CLI_TELEMETRY_ENABLED=false is set. Prompts go to Google under Gemini CLI terms.",
		docsURL:        "https://www.blorple.app/blog/mobile-coding-agents-setup#gemini",
		privacyURL:     "https://github.com/google-gemini/gemini-cli/blob/main/docs/tos-privacy.md",
		allowedHosts: []string{
			"generativelanguage.googleapis.com",
			"cloudcode-pa.googleapis.com",
			"oauth2.googleapis.com",
			"accounts.google.com",
		},
	},
	{
		id:             "qwen",
		name:           "Qwen Code",
		protocol:       "acp",
		binary:         "qwen",
		args:           []string{"--acp"},
		versionArgs:    []string{"--version"},
		requires64Bit:  false,
		credDirRel:     filepath.Join(".qwen", "oauth_creds.json"),
		altCredRels:    []string{filepath.Join(".qwen", "settings.json")},
		authEnvVars:    []string{"OPENAI_API_KEY", "DASHSCOPE_API_KEY"},
		installCommand: "pkg install -y nodejs git && npm install -g @qwen-code/qwen-code",
		signInCommand:  "qwen",
		telemetryNote:  "Prompts go to Qwen or your configured OpenAI-compatible provider.",
		docsURL:        "https://www.blorple.app/blog/mobile-coding-agents-setup#qwen",
		privacyURL:     "https://github.com/QwenLM/qwen-code",
		allowedHosts:   nil, // supports Qwen OAuth or custom OpenAI-compatible endpoints
	},
	{
		id:            "pi",
		name:          "pi",
		protocol:      "pi_rpc",
		binary:        "pi",
		args:          []string{"--mode", "rpc"},
		versionArgs:   []string{"--version"},
		requires64Bit: false,
		// pi writes "{}" to auth.json on first start; a real login is larger.
		credDirRel:     filepath.Join(".pi", "agent", "auth.json"),
		credMinBytes:   2,
		authEnvVars:    []string{"ANTHROPIC_API_KEY", "OPENAI_API_KEY", "GEMINI_API_KEY", "GROQ_API_KEY", "OPENROUTER_API_KEY"},
		forcedEnv:      []string{"PI_OFFLINE=1"},
		installCommand: "pkg install -y nodejs git && npm install -g --ignore-scripts @earendil-works/pi-coding-agent",
		signInCommand:  "pi",
		telemetryNote:  "PI_OFFLINE=1 is set and analytics stay off by default. Prompts go to whichever provider you signed in to inside pi.",
		docsURL:        "https://www.blorple.app/blog/mobile-coding-agents-setup#pi",
		privacyURL:     "https://docs.pi.dev/latest/rpc",
		allowedHosts:   nil, // multi-provider inside pi
	},
	{
		id:            "codex",
		name:          "Codex",
		protocol:      "codex_app_server",
		binary:        "codex",
		args:          []string{"app-server"},
		versionArgs:   []string{"--version"},
		requires64Bit: true,
		requiresGlibc: true,
		credDirRel:    filepath.Join(".codex", "auth.json"),
		authEnvVars:   []string{"OPENAI_API_KEY"},
		forcedEnv: []string{
			"CODEX_DISABLE_TELEMETRY=1",
		},
		installCommand: "npm install -g @openai/codex",
		signInCommand:  "codex login --device-auth",
		telemetryNote:  "Set analytics.enabled = false, feedback.enabled = false, check_for_update_on_startup = false in ~/.codex/config.toml. Prompts go to OpenAI.",
		docsURL:        "https://www.blorple.app/blog/mobile-coding-agents-setup#codex",
		privacyURL:     "https://openai.com/policies/privacy-policy",
		allowedHosts: []string{
			"api.openai.com",
			"chatgpt.com",
			"auth.openai.com",
		},
	},
	{
		id:             "claude",
		name:           "Claude Agent",
		protocol:       "claude_stream_json",
		binary:         "claude",
		args:           []string{"-p", "--output-format", "stream-json", "--input-format", "stream-json", "--include-partial-messages", "--verbose"},
		versionArgs:    []string{"--version"},
		requires64Bit:  true,
		requiresGlibc:  true,
		requiresAPIKey: "ANTHROPIC_API_KEY",
		// Or the user's own Claude Code sign-in (`claude auth login`), which
		// the official binary keeps and uses itself; the bridge only asks
		// `claude auth status` and never reads the credentials.
		statusArgs: []string{"auth", "status"},
		credDirRel: filepath.Join(".claude", ".credentials.json"),
		forcedEnv: []string{
			"CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1",
			"CLAUDE_CODE_DISABLE_OFFICIAL_MARKETPLACE_AUTOINSTALL=1",
			"ENABLE_CLAUDEAI_MCP_SERVERS=false",
		},
		installCommand: "npm install -g @anthropic-ai/claude-code",
		signInCommand:  "bash ~/blorple-setup.sh --agents-only --agents claude",
		telemetryNote:  "Claude Agent uses your own Claude Code sign-in (claude auth login) or an Anthropic API key from the environment or ~/.config/blorple-bridge/agent.env. Non-essential traffic env switches are set; prompts go to Anthropic.",
		docsURL:        "https://www.blorple.app/blog/mobile-coding-agents-setup#claude",
		privacyURL:     "https://code.claude.com/docs/en/legal-and-compliance",
		allowedHosts: []string{
			"api.anthropic.com",
			"console.anthropic.com",
			"platform.claude.com",
			"claude.ai",
		},
	},
}

type AgentRelayFrame struct {
	Type         string `json:"type"` // "line" | "stderr" | "gap" | "egress_blocked" | "exit"
	Seq          uint64 `json:"seq,omitempty"`
	Data         string `json:"data,omitempty"`
	MissedBefore uint64 `json:"missedBefore,omitempty"`
	LastSeq      uint64 `json:"lastSeq,omitempty"`
	Host         string `json:"host,omitempty"`
	ExitCode     *int   `json:"exitCode,omitempty"`
	Status       string `json:"status,omitempty"`
}

type AgentSessionInfo struct {
	ID                string    `json:"id"`
	AgentID           string    `json:"agentId"`
	Name              string    `json:"name"`
	Protocol          string    `json:"protocol"`
	Cwd               string    `json:"cwd"`
	PermissionMode    string    `json:"permissionMode"`
	Status            string    `json:"status"` // "running" | "exited"
	ExitCode          *int      `json:"exitCode,omitempty"`
	LastSeq           uint64    `json:"lastSeq"`
	EgressProxyActive bool      `json:"egressProxyActive"`
	BlockedHosts      []string  `json:"blockedHosts,omitempty"`
	CreatedAt         time.Time `json:"createdAt"`
}

type AgentSession struct {
	mu           sync.Mutex
	info         AgentSessionInfo
	cmd          *exec.Cmd
	stdin        io.WriteCloser
	modeFilePath string
	egressProxy  *EgressProxy

	replay      []AgentRelayFrame
	replayBytes int
	maxFrames   int
	maxBytes    int
	lastSeq     uint64
	subscribers map[chan AgentRelayFrame]struct{}
	closed      bool
	// detachedAt is when the last client stream left (or the session
	// started); zero while a client is attached.
	detachedAt time.Time
	// lastOutputAt is when the agent last wrote a line.
	lastOutputAt time.Time
}

// idleFor reports how long the session has had neither a client nor output
// from its agent. An agent that works on while the app is closed is not idle.
// ok is false while a client is attached.
func (s *AgentSession) idleFor(now time.Time) (idle time.Duration, running, ok bool) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if len(s.subscribers) > 0 || s.detachedAt.IsZero() {
		return 0, false, false
	}
	since := s.detachedAt
	if s.lastOutputAt.After(since) {
		since = s.lastOutputAt
	}
	return now.Sub(since), !s.closed && s.info.Status == "running", true
}

func (s *AgentSession) Snapshot() AgentSessionInfo {
	s.mu.Lock()
	defer s.mu.Unlock()
	snap := s.info
	snap.LastSeq = s.lastSeq
	if s.egressProxy != nil {
		snap.BlockedHosts = s.egressProxy.BlockedHosts()
	}
	return snap
}

func (s *AgentSession) appendFrame(frame AgentRelayFrame) {
	s.mu.Lock()
	if frame.Type == "line" || frame.Type == "stderr" {
		s.lastSeq++
		s.lastOutputAt = time.Now()
		frame.Seq = s.lastSeq
		size := len(frame.Data) + 32
		s.replay = append(s.replay, frame)
		s.replayBytes += size
		for len(s.replay) > s.maxFrames || (s.replayBytes > s.maxBytes && len(s.replay) > 1) {
			evicted := s.replay[0]
			s.replay = s.replay[1:]
			s.replayBytes -= len(evicted.Data) + 32
			if s.replayBytes < 0 {
				s.replayBytes = 0
			}
		}
	}
	subs := make([]chan AgentRelayFrame, 0, len(s.subscribers))
	for ch := range s.subscribers {
		subs = append(subs, ch)
	}
	s.mu.Unlock()

	for _, ch := range subs {
		select {
		case ch <- frame:
		default:
			// Slow consumer will reconnect with ?after=N and receive replay or gap.
		}
	}
}

// Subscribe returns a gap notice (if `after` predates the oldest retained
// sequence number), buffered frames strictly after `after`, a live stream
// channel, and an unsubscribe callback.
func (s *AgentSession) Subscribe(after uint64) (gap *AgentRelayFrame, initial []AgentRelayFrame, ch chan AgentRelayFrame, unsubscribe func()) {
	ch = make(chan AgentRelayFrame, 256)
	s.mu.Lock()
	if len(s.replay) > 0 {
		oldest := s.replay[0].Seq
		if after > 0 && after+1 < oldest {
			gap = &AgentRelayFrame{
				Type:         "gap",
				MissedBefore: oldest,
				LastSeq:      s.lastSeq,
			}
		} else if after == 0 && oldest > 1 {
			gap = &AgentRelayFrame{
				Type:         "gap",
				MissedBefore: oldest,
				LastSeq:      s.lastSeq,
			}
		}
		for _, f := range s.replay {
			if f.Seq > after {
				initial = append(initial, f)
			}
		}
	}
	if s.info.Status == "exited" {
		initial = append(initial, AgentRelayFrame{
			Type:     "exit",
			Status:   "exited",
			ExitCode: s.info.ExitCode,
		})
	}
	s.subscribers[ch] = struct{}{}
	s.detachedAt = time.Time{}
	s.mu.Unlock()

	unsubscribe = func() {
		s.mu.Lock()
		delete(s.subscribers, ch)
		if len(s.subscribers) == 0 {
			s.detachedAt = time.Now()
		}
		s.mu.Unlock()
	}
	return gap, initial, ch, unsubscribe
}

// WriteLine writes one LF-delimited JSON line to the agent's stdin.
// Never logs the line content (contains prompts and code).
func (s *AgentSession) WriteLine(line string) error {
	s.mu.Lock()
	stdin := s.stdin
	closed := s.closed
	s.mu.Unlock()
	if closed || stdin == nil {
		return errors.New("agent session is closed")
	}
	clean := strings.TrimRight(line, "\r\n")
	_, err := io.WriteString(stdin, clean+"\n")
	return err
}

func (s *AgentSession) CloseStdin() error {
	s.mu.Lock()
	stdin := s.stdin
	s.stdin = nil
	s.mu.Unlock()
	if stdin != nil {
		return stdin.Close()
	}
	return nil
}

func (s *AgentSession) SetPermissionMode(mode string) error {
	mode = sanitizeCloudPermissionMode(mode)
	s.mu.Lock()
	s.info.PermissionMode = mode
	path := s.modeFilePath
	s.mu.Unlock()
	if path != "" {
		return os.WriteFile(path, []byte(mode), 0o600)
	}
	return nil
}

func (s *AgentSession) Close() error {
	s.mu.Lock()
	if s.closed {
		s.mu.Unlock()
		return nil
	}
	s.closed = true
	stdin := s.stdin
	s.stdin = nil
	cmd := s.cmd
	proxy := s.egressProxy
	s.egressProxy = nil
	modeFile := s.modeFilePath
	s.mu.Unlock()

	if stdin != nil {
		_ = stdin.Close()
	}
	if cmd != nil && cmd.Process != nil {
		killProcessTree(cmd)
	}
	if proxy != nil {
		_ = proxy.Close()
	}
	if modeFile != "" {
		_ = os.Remove(modeFile)
	}
	return nil
}

type StartAgentSessionRequest struct {
	SessionID      string `json:"sessionId,omitempty"`
	Cwd            string `json:"cwd,omitempty"`
	PermissionMode string `json:"permissionMode,omitempty"`
	EgressFilter   bool   `json:"egressFilter,omitempty"`
	Model          string `json:"model,omitempty"`
}

type AgentManager struct {
	mu              sync.RWMutex
	workspaceRoot   string
	configDir       string
	backend         string
	allowBroad      bool
	maxSessions     int
	replayMaxFrames int
	replayMaxBytes  int
	sessions        map[string]*AgentSession

	// Test-only override for starting a mock process without exposing command
	// execution over HTTP.
	testSpecOverride map[string]agentAllowSpec

	// versionCache remembers successful native --version probes by file
	// identity: a Node CLI can take seconds to print its version on a phone.
	versionCache map[string]string

	limits usageLimitsCache
	usage  *usageScanner
}

func NewAgentManager(workspaceRoot, configDir, backend string, allowBroad bool, maxSessions int) *AgentManager {
	if maxSessions <= 0 {
		maxSessions = 6
	}
	return &AgentManager{
		workspaceRoot:   workspaceRoot,
		configDir:       configDir,
		backend:         backend,
		allowBroad:      allowBroad,
		maxSessions:     maxSessions,
		replayMaxFrames: agentReplayMaxFrames,
		replayMaxBytes:  agentReplayMaxBytes,
		sessions:        make(map[string]*AgentSession),
		usage:           &usageScanner{path: filepath.Join(configDir, "usage-cache.json")},
	}
}

func sanitizeCloudPermissionMode(raw string) string {
	switch strings.TrimSpace(raw) {
	case "manual", "acceptEdits", "plan", "build":
		return strings.TrimSpace(raw)
	default:
		// Never allow bypassAll for cloud agents.
		return "manual"
	}
}

func is64BitArch(arch string) bool {
	return arch == "arm64" || arch == "amd64" || arch == "riscv64"
}

func (m *AgentManager) specs() []agentAllowSpec {
	m.mu.RLock()
	overrides := m.testSpecOverride
	m.mu.RUnlock()
	out := make([]agentAllowSpec, 0, len(allowedAgentSpecs))
	for _, spec := range allowedAgentSpecs {
		if ov, ok := overrides[spec.id]; ok {
			out = append(out, ov)
		} else {
			out = append(out, spec)
		}
	}
	return out
}

func (m *AgentManager) lookupSpec(id string) (agentAllowSpec, bool) {
	for _, s := range m.specs() {
		if s.id == id {
			return s, true
		}
	}
	return agentAllowSpec{}, false
}

func commonAgentBinDirs(extraDirs ...string) []string {
	home, _ := os.UserHomeDir()
	prefix := strings.TrimSpace(os.Getenv("PREFIX"))
	candidates := make([]string, 0, len(extraDirs)+10)
	candidates = append(candidates, extraDirs...)
	if home != "" {
		candidates = append(candidates,
			filepath.Join(home, ".opencode", "bin"),
			filepath.Join(home, ".local", "bin"),
			filepath.Join(home, ".antigravity", "bin"),
			filepath.Join(home, ".npm-global", "bin"),
			filepath.Join(home, ".bun", "bin"),
			filepath.Join(home, ".cargo", "bin"),
			filepath.Join(home, "bin"),
		)
	}
	if prefix != "" {
		candidates = append(candidates, filepath.Join(prefix, "bin"))
	}
	if runtime.GOOS != "windows" {
		candidates = append(candidates, "/usr/local/bin")
	}
	seen := make(map[string]struct{}, len(candidates))
	out := make([]string, 0, len(candidates))
	for _, d := range candidates {
		d = strings.TrimSpace(d)
		if d == "" {
			continue
		}
		cleaned := filepath.Clean(d)
		if _, dup := seen[cleaned]; dup {
			continue
		}
		seen[cleaned] = struct{}{}
		out = append(out, cleaned)
	}
	return out
}

func mergePathEnv(baseEnv []string, extraDirs ...string) []string {
	dirs := commonAgentBinDirs(extraDirs...)
	pathIdx := -1
	existingPath := ""
	out := make([]string, 0, len(baseEnv)+1)
	for _, entry := range baseEnv {
		if strings.HasPrefix(entry, "PATH=") {
			pathIdx = len(out)
			existingPath = strings.TrimPrefix(entry, "PATH=")
		}
		out = append(out, entry)
	}
	parts := make([]string, 0, len(dirs)+8)
	seen := map[string]struct{}{}
	add := func(p string) {
		p = strings.TrimSpace(p)
		if p == "" {
			return
		}
		if _, ok := seen[p]; ok {
			return
		}
		seen[p] = struct{}{}
		parts = append(parts, p)
	}
	for _, d := range dirs {
		add(d)
	}
	for _, p := range filepath.SplitList(existingPath) {
		add(p)
	}
	joined := "PATH=" + strings.Join(parts, string(os.PathListSeparator))
	if pathIdx >= 0 {
		out[pathIdx] = joined
	} else {
		out = append(out, joined)
	}
	return out
}

func (m *AgentManager) customPathsFile() string {
	return filepath.Join(m.configDir, "agent-paths.json")
}

func (m *AgentManager) loadCustomPaths() map[string]string {
	out := map[string]string{}
	data, err := os.ReadFile(m.customPathsFile())
	if err != nil {
		return out
	}
	_ = json.Unmarshal(data, &out)
	return out
}

func (m *AgentManager) saveCustomPaths(paths map[string]string) error {
	if err := os.MkdirAll(m.configDir, 0o700); err != nil {
		return err
	}
	data, err := json.MarshalIndent(paths, "", "  ")
	if err != nil {
		return err
	}
	return os.WriteFile(m.customPathsFile(), data, 0o600)
}

func expandUserPath(raw string) string {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return ""
	}
	home, _ := os.UserHomeDir()
	if home != "" {
		if trimmed == "~" {
			return home
		}
		if strings.HasPrefix(trimmed, "~/") || strings.HasPrefix(trimmed, `~\`) {
			return filepath.Join(home, trimmed[2:])
		}
		trimmed = strings.ReplaceAll(trimmed, "$HOME", home)
	}
	if prefix := os.Getenv("PREFIX"); prefix != "" {
		trimmed = strings.ReplaceAll(trimmed, "$PREFIX", prefix)
	}
	return filepath.Clean(trimmed)
}

func (m *AgentManager) SetCustomPath(agentID, rawPath string) (AgentDescriptor, error) {
	spec, ok := m.lookupSpec(agentID)
	if !ok {
		return AgentDescriptor{}, fmt.Errorf("agent %q is not in the bridge allow-list", agentID)
	}
	cleaned := expandUserPath(rawPath)
	if cleaned != "" && IsSensitiveCredentialPath(cleaned) {
		return AgentDescriptor{}, ErrSensitiveCredentialPath
	}
	m.mu.Lock()
	paths := m.loadCustomPaths()
	if cleaned == "" {
		delete(paths, agentID)
	} else {
		paths[agentID] = cleaned
	}
	err := m.saveCustomPaths(paths)
	m.mu.Unlock()
	if err != nil {
		return AgentDescriptor{}, err
	}
	return m.probeAgent(spec), nil
}

func (m *AgentManager) UninstallAgent(agentID string) (AgentDescriptor, error) {
	spec, ok := m.lookupSpec(agentID)
	if !ok {
		return AgentDescriptor{}, fmt.Errorf("agent %q is not in the bridge allow-list", agentID)
	}

	// Stop any active sessions for this agent first.
	m.mu.Lock()
	var toClose []*AgentSession
	for sid, sess := range m.sessions {
		if sess.Snapshot().AgentID == agentID {
			toClose = append(toClose, sess)
			delete(m.sessions, sid)
		}
	}
	paths := m.loadCustomPaths()
	customPath := paths[agentID]
	delete(paths, agentID)
	_ = m.saveCustomPaths(paths)
	m.mu.Unlock()

	for _, sess := range toClose {
		_ = sess.Close()
	}

	home, _ := os.UserHomeDir()
	prefix := strings.TrimSpace(os.Getenv("PREFIX"))

	safeRemoveFile := func(p string) {
		p = strings.TrimSpace(p)
		if p == "" || IsSensitiveCredentialPath(p) {
			return
		}
		if st, err := os.Lstat(p); err == nil && !st.IsDir() {
			_ = os.Remove(p)
		}
	}

	safeRemoveDedicatedDir := func(dir string) {
		dir = filepath.Clean(strings.TrimSpace(dir))
		if dir == "" || dir == "/" || dir == "." || IsSensitiveCredentialPath(dir) {
			return
		}
		if home != "" && dir == filepath.Clean(home) {
			return
		}
		if prefix != "" && (dir == filepath.Clean(prefix) || dir == filepath.Clean(filepath.Join(prefix, "bin"))) {
			return
		}
		if dir == "/usr/bin" || dir == "/usr/local/bin" || (home != "" && dir == filepath.Clean(filepath.Join(home, ".local", "bin"))) {
			return
		}
		_ = os.RemoveAll(dir)
	}

	// Remove registered custom location (either single binary or dedicated agent folder).
	if customPath != "" {
		if st, err := os.Lstat(customPath); err == nil {
			if st.IsDir() {
				safeRemoveFile(filepath.Join(customPath, spec.binary))
				safeRemoveFile(filepath.Join(customPath, "bin", spec.binary))
				// Only remove the whole custom directory when it's a dedicated agent directory.
				base := strings.ToLower(filepath.Base(customPath))
				if strings.Contains(base, spec.id) || strings.Contains(base, spec.binary) {
					safeRemoveDedicatedDir(customPath)
				}
			} else {
				safeRemoveFile(customPath)
			}
		}
	}

	// Remove standalone installer directories/symlinks for known agents.
	if home != "" {
		safeRemoveFile(filepath.Join(home, ".local", "bin", spec.binary))
		safeRemoveFile(filepath.Join(home, "bin", spec.binary))
		if spec.id == "opencode" {
			safeRemoveDedicatedDir(filepath.Join(home, ".opencode"))
		}
		if spec.id == "agy" {
			safeRemoveDedicatedDir(filepath.Join(home, ".antigravity"))
		}
	}
	if prefix != "" {
		// Remove Termux symlink if present.
		link := filepath.Join(prefix, "bin", spec.binary)
		if st, err := os.Lstat(link); err == nil && st.Mode()&os.ModeSymlink != 0 {
			_ = os.Remove(link)
		}
	}

	return m.probeAgent(spec), nil
}

// prootRootfsCandidates lists where proot-distro keeps a container's root
// filesystem: v5+ uses containers/<name>/rootfs, v4 used installed-rootfs/<name>.
func prootRootfsCandidates(prefix, distro string) []string {
	if prefix == "" {
		return nil
	}
	base := filepath.Join(prefix, "var", "lib", "proot-distro")
	return []string{
		filepath.Join(base, "containers", distro, "rootfs"),
		filepath.Join(base, "installed-rootfs", distro),
	}
}

// detectProotDistro returns the first installed Debian or Ubuntu proot-distro
// container and its root filesystem path.
func (m *AgentManager) detectProotDistro() (distro, rootfs string) {
	if m.backend != "termux" {
		return "", ""
	}
	if _, err := exec.LookPath("proot-distro"); err != nil {
		return "", ""
	}
	prefix := os.Getenv("PREFIX")
	for _, d := range []string{"debian", "ubuntu"} {
		for _, p := range prootRootfsCandidates(prefix, d) {
			if st, err := os.Stat(filepath.Join(p, "etc")); err == nil && st.IsDir() {
				return d, p
			}
		}
	}
	return "", ""
}

// prootAgentPath is the PATH used inside the container: the agents' own
// install folders and the distro's bin folders come before Termux's, so a
// glibc agent never resolves to a Termux (Bionic) build by accident.
const prootAgentPath = `$HOME/.opencode/bin:$HOME/.local/bin:$HOME/.npm-global/bin:$HOME/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin`

const (
	nativeProbeTimeout = 30 * time.Second
	prootProbeTimeout  = 30 * time.Second
)

type resolvedAgentBinary struct {
	execBinary  string
	installPath string
	prootDistro string
	prootRootfs string
	extraDirs   []string
	version     string
	diagnostic  string
	found       bool
	runnable    bool
}

// scriptCommand returns how to start path: Go starts programs with a raw
// execve, which on Android skips Termux's termux-exec shim, so a script whose
// first line names /usr/bin/env or another FHS path (every npm CLI) fails
// with "no such file or directory". The interpreter is resolved here instead.
func scriptCommand(path string, env []string) (bin string, prefixArgs []string) {
	f, err := os.Open(path)
	if err != nil {
		return path, nil
	}
	defer f.Close()
	head := make([]byte, 256)
	n, _ := io.ReadFull(f, head)
	head = head[:n]
	if !bytes.HasPrefix(head, []byte("#!")) {
		return path, nil
	}
	line := string(head[2:])
	if i := strings.IndexByte(line, '\n'); i >= 0 {
		line = line[:i]
	}
	fields := strings.Fields(strings.TrimSpace(line))
	if len(fields) == 0 {
		return path, nil
	}
	interp, args := fields[0], fields[1:]
	if filepath.Base(interp) == "env" {
		// "#!/usr/bin/env [-S] node [args]"
		for len(args) > 0 && strings.HasPrefix(args[0], "-") {
			args = args[1:]
		}
		if len(args) == 0 {
			return path, nil
		}
		interp, args = args[0], args[1:]
	}
	if _, err := os.Stat(interp); err != nil || !filepath.IsAbs(interp) {
		resolved := lookPathIn(filepath.Base(interp), env)
		if resolved == "" {
			return path, nil
		}
		interp = resolved
	}
	return interp, append(append([]string(nil), args...), path)
}

// lookPathIn finds name in the PATH of env (falling back to the bridge's own).
func lookPathIn(name string, env []string) string {
	pathVal := os.Getenv("PATH")
	for _, kv := range env {
		if strings.HasPrefix(kv, "PATH=") {
			pathVal = strings.TrimPrefix(kv, "PATH=")
		}
	}
	for _, dir := range filepath.SplitList(pathVal) {
		if dir == "" {
			continue
		}
		cand := filepath.Join(dir, name)
		if isRegularExecutable(cand) {
			return cand
		}
	}
	return ""
}

func isRegularExecutable(p string) bool {
	st, err := os.Stat(p)
	if err != nil || st.IsDir() {
		return false
	}
	if runtime.GOOS == "windows" {
		return true
	}
	return st.Mode()&0o111 != 0
}

func (m *AgentManager) resolveAgentBinary(spec agentAllowSpec) resolvedAgentBinary {
	customPaths := m.loadCustomPaths()
	customRaw := strings.TrimSpace(customPaths[spec.id])
	extraDirs := make([]string, 0, 4)

	candidateFiles := make([]string, 0, 14)
	addFile := func(p string) {
		p = strings.TrimSpace(p)
		if p == "" {
			return
		}
		cleaned := filepath.Clean(p)
		for _, existing := range candidateFiles {
			if existing == cleaned {
				return
			}
		}
		candidateFiles = append(candidateFiles, cleaned)
	}

	if customRaw != "" {
		expanded := expandUserPath(customRaw)
		if st, err := os.Stat(expanded); err == nil && st.IsDir() {
			extraDirs = append(extraDirs, expanded, filepath.Join(expanded, "bin"))
			addFile(filepath.Join(expanded, spec.binary))
			addFile(filepath.Join(expanded, "bin", spec.binary))
		} else {
			extraDirs = append(extraDirs, filepath.Dir(expanded))
			addFile(expanded)
		}
	}

	if looked, err := exec.LookPath(spec.binary); err == nil {
		addFile(looked)
	}

	for _, dir := range commonAgentBinDirs(extraDirs...) {
		addFile(filepath.Join(dir, spec.binary))
		if runtime.GOOS == "windows" {
			addFile(filepath.Join(dir, spec.binary+".exe"))
			addFile(filepath.Join(dir, spec.binary+".cmd"))
		}
	}

	probeEnv := mergePathEnv(os.Environ(), extraDirs...)
	var foundNotRunnable resolvedAgentBinary

	for _, cand := range candidateFiles {
		if !isRegularExecutable(cand) {
			continue
		}
		ver, stderrOut, ok := m.probeNativeVersion(cand, probeEnv, spec.versionArgs)
		if ok {
			return resolvedAgentBinary{
				execBinary:  cand,
				installPath: cand,
				extraDirs:   append(extraDirs, filepath.Dir(cand)),
				version:     ver,
				found:       true,
				runnable:    true,
			}
		}
		if !foundNotRunnable.found {
			diag := strings.TrimSpace(stderrOut)
			if diag == "" {
				diag = fmt.Sprintf("Found at %s, but failed to execute", cand)
			}
			if spec.requiresGlibc && m.backend == "termux" {
				diag = fmt.Sprintf("Found at %s, but this binary needs glibc (install Debian via proot-distro in Termux or use Android Linux Terminal)", cand)
			}
			foundNotRunnable = resolvedAgentBinary{
				execBinary:  cand,
				installPath: cand,
				extraDirs:   append(extraDirs, filepath.Dir(cand)),
				diagnostic:  diag,
				found:       true,
				runnable:    false,
			}
		}
	}

	// Fallback: check inside Termux proot-distro (debian / ubuntu) for glibc CLIs.
	if spec.requiresGlibc {
		if distro, rootfs := m.detectProotDistro(); distro != "" {
			shellCmd := fmt.Sprintf(
				`export PATH="%s:$PATH"; p="$(command -v %s)" || exit 127; case "$p" in /data/*) exit 127;; esac; %s %s`,
				prootAgentPath, spec.binary, spec.binary, strings.Join(spec.versionArgs, " "),
			)
			ver, stderrOut, ok := probeCommandVersionWithEnv(prootProbeTimeout, "proot-distro", probeEnv, "login", distro, "--", "bash", "-lc", shellCmd)
			if ok {
				return resolvedAgentBinary{
					execBinary:  spec.binary,
					installPath: "proot:" + distro + ":" + spec.binary,
					prootDistro: distro,
					prootRootfs: rootfs,
					extraDirs:   extraDirs,
					version:     ver,
					found:       true,
					runnable:    true,
				}
			}
			if !foundNotRunnable.found && stderrOut != "" {
				// Present in the container but failing to start.
				foundNotRunnable = resolvedAgentBinary{
					execBinary:  spec.binary,
					installPath: "proot:" + distro + ":" + spec.binary,
					prootDistro: distro,
					prootRootfs: rootfs,
					diagnostic:  stderrOut,
					found:       true,
				}
			}
		}
	}

	return foundNotRunnable
}

// probeNativeVersion runs `binary --version` (through its script interpreter
// when it is one), reusing an earlier answer while the file is unchanged.
func (m *AgentManager) probeNativeVersion(binary string, env []string, versionArgs []string) (string, string, bool) {
	key := ""
	if st, err := os.Stat(binary); err == nil {
		key = fmt.Sprintf("%s|%d|%d", binary, st.Size(), st.ModTime().UnixNano())
		m.mu.RLock()
		ver, ok := m.versionCache[key]
		m.mu.RUnlock()
		if ok {
			return ver, "", true
		}
	}
	bin, prefixArgs := scriptCommand(binary, env)
	ver, stderrOut, ok := probeCommandVersionWithEnv(nativeProbeTimeout, bin, env, append(prefixArgs, versionArgs...)...)
	if ok && key != "" {
		m.mu.Lock()
		if m.versionCache == nil {
			m.versionCache = map[string]string{}
		}
		m.versionCache[key] = ver
		m.mu.Unlock()
	}
	return ver, stderrOut, ok
}

// agentHomes returns the home folders an agent's sign-in files can live in:
// the container's /root for agents running in proot, else the user's home.
func agentHomes(resolved resolvedAgentBinary) []string {
	if resolved.prootRootfs != "" {
		return []string{filepath.Join(resolved.prootRootfs, "root")}
	}
	home, _ := os.UserHomeDir()
	if home == "" {
		return nil
	}
	return []string{home}
}

func (m *AgentManager) probeAgent(spec agentAllowSpec) AgentDescriptor {
	arch := runtime.GOARCH
	supported := !spec.requires64Bit || is64BitArch(arch)
	desc := AgentDescriptor{
		ID:              spec.id,
		Name:            spec.name,
		Protocol:        spec.protocol,
		Arch:            arch,
		SupportedOnArch: supported,
		Runtime:         "native",
		InstallCommand:  spec.installCommand,
		SignInCommand:   spec.signInCommand,
		TelemetryNote:   spec.telemetryNote,
		DocsURL:         spec.docsURL,
		PrivacyURL:      spec.privacyURL,
		AllowedHosts:    spec.allowedHosts,
	}

	if !supported {
		desc.State = "unsupported_arch"
		desc.Runtime = "unavailable"
		return desc
	}

	resolved := m.resolveAgentBinary(spec)
	if !resolved.found {
		desc.Installed = false
		desc.State = "not_installed"
		if spec.requiresGlibc && m.backend == "termux" {
			if distro, _ := m.detectProotDistro(); distro == "" {
				desc.Runtime = "unavailable"
			}
		}
		return desc
	}

	desc.Installed = true
	desc.InstallPath = resolved.installPath
	desc.Version = resolved.version
	if resolved.prootDistro != "" {
		desc.Runtime = "proot_" + resolved.prootDistro
	} else if m.backend == "avf_linux" {
		desc.Runtime = "avf_linux"
	}

	if !resolved.runnable {
		desc.State = "runtime_error"
		desc.Diagnostic = resolved.diagnostic
		return desc
	}

	// Claude Agent: an API key, or the user's own Claude Code sign-in.
	if spec.requiresAPIKey != "" {
		if m.lookupAgentEnv(spec.requiresAPIKey) != "" || agentSignedIn(spec, resolved) {
			desc.State = "ready"
			return desc
		}
		if len(spec.statusArgs) > 0 || spec.credDirRel != "" {
			desc.State = "sign_in_required"
		} else {
			desc.State = "api_key_required"
		}
		return desc
	}

	// OpenCode ships built-in free models (OpenCode Zen) and works immediately
	// over ACP even before `opencode auth login`.
	if spec.id == "opencode" {
		desc.State = "ready"
		return desc
	}

	// Credential check: the agent's own status command when it has one,
	// otherwise file existence via os.Stat only (never read/open/log contents!)
	if spec.credDirRel != "" || len(spec.altCredRels) > 0 || len(spec.authEnvVars) > 0 || len(spec.statusArgs) > 0 {
		if agentSignedIn(spec, resolved) {
			desc.State = "ready"
			return desc
		}
		for _, envKey := range spec.authEnvVars {
			if m.lookupAgentEnv(envKey) != "" {
				desc.State = "ready"
				return desc
			}
		}
		desc.State = "sign_in_required"
		return desc
	}

	desc.State = "ready"
	return desc
}

// probeSignInStatus runs a native agent's own status command (exit 0 means
// signed in). known is false when there is no such command or it could not
// give an answer, so the caller falls back to the credential file check.
func probeSignInStatus(spec agentAllowSpec, resolved resolvedAgentBinary) (signedIn, known bool) {
	if len(spec.statusArgs) == 0 {
		return false, false
	}
	// Container agents are asked inside the container. API keys are not passed,
	// so this reports the agent's own sign-in only.
	timeout := nativeProbeTimeout
	if resolved.prootDistro != "" {
		timeout = prootProbeTimeout
	}
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	cmd := agentCommand(ctx, resolved, spec.statusArgs, nil)
	err := cmd.Run()
	if err == nil || errors.Is(err, exec.ErrWaitDelay) {
		return true, true
	}
	// Exit 1 is "not signed in"; anything else (127 not found, a container
	// that failed to start, a timeout) leaves the answer unknown.
	var exitErr *exec.ExitError
	if errors.As(err, &exitErr) && ctx.Err() == nil && exitErr.ExitCode() == 1 {
		return false, true
	}
	return false, false
}

// agentSignedIn reports the agent's own sign-in: its status command when it
// has one and it answers, otherwise the credential file check.
func agentSignedIn(spec agentAllowSpec, resolved resolvedAgentBinary) bool {
	if signedIn, known := probeSignInStatus(spec, resolved); known {
		return signedIn
	}
	return credentialFilePresent(spec, resolved)
}

// credentialFilePresent reports whether a sign-in file exists, using os.Stat
// only; the file is never opened.
func credentialFilePresent(spec agentAllowSpec, resolved resolvedAgentBinary) bool {
	for _, home := range agentHomes(resolved) {
		if spec.credDirRel != "" {
			if st, err := os.Stat(filepath.Join(home, spec.credDirRel)); err == nil {
				if spec.credMinBytes == 0 || (!st.IsDir() && st.Size() > spec.credMinBytes) {
					return true
				}
			}
		}
		for _, alt := range spec.altCredRels {
			if alt == "" {
				continue
			}
			if _, err := os.Stat(filepath.Join(home, alt)); err == nil {
				return true
			}
		}
	}
	return false
}

func probeCommandVersionWithEnv(timeout time.Duration, binary string, env []string, args ...string) (string, string, bool) {
	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()
	cmd := exec.CommandContext(ctx, binary, args...)
	if len(env) > 0 {
		cmd.Env = env
	}
	// Node CLIs keep child processes alive; never wait for them past the kill.
	cmd.WaitDelay = time.Second
	var stdout, stderr bytes.Buffer
	cmd.Stdout = &stdout
	cmd.Stderr = &stderr
	err := cmd.Run()
	// ErrWaitDelay means the command exited successfully but left a child
	// holding its output, so the answer is good.
	if err != nil && !errors.Is(err, exec.ErrWaitDelay) {
		errLine := strings.TrimSpace(stderr.String())
		if idx := strings.IndexByte(errLine, '\n'); idx >= 0 {
			errLine = strings.TrimSpace(errLine[:idx])
		}
		if errLine == "" && ctx.Err() != nil {
			errLine = fmt.Sprintf("%s did not answer --version within %s", filepath.Base(binary), timeout)
		}
		if len(errLine) > 160 {
			errLine = errLine[:160]
		}
		return "", errLine, false
	}
	line := strings.TrimSpace(stdout.String())
	if line == "" {
		line = strings.TrimSpace(stderr.String())
	}
	if idx := strings.IndexByte(line, '\n'); idx >= 0 {
		line = strings.TrimSpace(line[:idx])
	}
	if len(line) > 80 {
		line = line[:80]
	}
	return line, "", true
}

// ListAgents probes every allow-listed agent concurrently: each probe can take
// seconds (Node start-up, proot container start), so a serial scan would run
// past the app's request timeout.
func (m *AgentManager) ListAgents() []AgentDescriptor {
	specs := m.specs()
	out := make([]AgentDescriptor, len(specs))
	var wg sync.WaitGroup
	for i, s := range specs {
		wg.Add(1)
		go func(i int, s agentAllowSpec) {
			defer wg.Done()
			out[i] = m.probeAgent(s)
		}(i, s)
	}
	wg.Wait()
	return out
}

// agentEnvFile holds agent API keys saved by setup.sh or the app (KEY=value
// lines, mode 0600), so a key works without restarting the bridge.
func (m *AgentManager) agentEnvFile() string {
	return filepath.Join(m.configDir, "agent.env")
}

// agentEnvKeys are the only variables read from the agent env file.
func agentEnvKeys() map[string]struct{} {
	keys := map[string]struct{}{}
	for _, s := range allowedAgentSpecs {
		if s.requiresAPIKey != "" {
			keys[s.requiresAPIKey] = struct{}{}
		}
		for _, k := range s.authEnvVars {
			keys[k] = struct{}{}
		}
	}
	return keys
}

func (m *AgentManager) loadAgentEnvFile() map[string]string {
	out := map[string]string{}
	data, err := os.ReadFile(m.agentEnvFile())
	if err != nil {
		return out
	}
	allowed := agentEnvKeys()
	for _, line := range strings.Split(string(data), "\n") {
		line = strings.TrimSpace(strings.TrimPrefix(strings.TrimSpace(line), "export "))
		key, value, ok := strings.Cut(line, "=")
		if !ok {
			continue
		}
		key = strings.TrimSpace(key)
		if _, ok := allowed[key]; !ok {
			continue
		}
		value = strings.TrimSpace(value)
		if len(value) >= 2 && (value[0] == '"' || value[0] == '\'') && value[len(value)-1] == value[0] {
			value = value[1 : len(value)-1]
		}
		if value != "" {
			out[key] = value
		}
	}
	return out
}

// lookupAgentEnv reads an agent key from the bridge's environment, then from
// the agent env file.
func (m *AgentManager) lookupAgentEnv(key string) string {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		return v
	}
	return m.loadAgentEnvFile()[key]
}

// specEnvKeys are the API key variables an agent may read.
func specEnvKeys(spec agentAllowSpec) []string {
	keys := append([]string(nil), spec.authEnvVars...)
	if spec.requiresAPIKey != "" {
		keys = append(keys, spec.requiresAPIKey)
	}
	return keys
}

// writeProotEnvFile writes the variables a container agent needs to a 0600
// file the container shell sources and deletes: proot-distro login starts
// with a clean environment, and passing keys as -e arguments would put them
// on the process command line.
func writeProotEnvFile(dir, sid string, env []string) (string, error) {
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return "", err
	}
	var b strings.Builder
	for _, kv := range env {
		key, value, ok := strings.Cut(kv, "=")
		if !ok || key == "" || strings.ContainsAny(key, " \t\n'\"$`;") {
			continue
		}
		b.WriteString("export " + key + "=" + shellSingleQuote(value) + "\n")
	}
	path := filepath.Join(dir, sid+".env")
	if err := os.WriteFile(path, []byte(b.String()), 0o600); err != nil {
		return "", err
	}
	return path, nil
}

func shellSingleQuote(s string) string {
	return "'" + strings.ReplaceAll(s, "'", `'\''`) + "'"
}

func (m *AgentManager) StartSession(agentID string, req StartAgentSessionRequest) (*AgentSession, error) {
	spec, ok := m.lookupSpec(agentID)
	if !ok {
		return nil, fmt.Errorf("agent %q is not in the bridge allow-list", agentID)
	}
	if spec.requires64Bit && !is64BitArch(runtime.GOARCH) {
		return nil, fmt.Errorf("agent %q requires a 64-bit CPU architecture (current: %s)", agentID, runtime.GOARCH)
	}

	m.mu.RLock()
	active := 0
	for _, s := range m.sessions {
		if s.Snapshot().Status == "running" {
			active++
		}
	}
	maxSess := m.maxSessions
	m.mu.RUnlock()
	if active >= maxSess && m.evictIdleSession(time.Now()) {
		active--
	}
	if active >= maxSess {
		return nil, fmt.Errorf("maximum concurrent agent sessions (%d) reached", maxSess)
	}

	sid := strings.TrimSpace(req.SessionID)
	if sid == "" {
		sid = "ag_" + randomHex(6)
	}

	var cwd string
	var err error
	if strings.TrimSpace(req.Cwd) != "" {
		cwd, err = ResolveSafePath(m.workspaceRoot, req.Cwd, m.allowBroad)
		if err != nil {
			return nil, err
		}
	} else {
		cwd, err = ResolveSafePath(m.workspaceRoot, filepath.Join("sessions", sid), false)
		if err != nil {
			return nil, err
		}
	}
	if err := os.MkdirAll(cwd, 0o755); err != nil {
		return nil, err
	}

	permMode := sanitizeCloudPermissionMode(req.PermissionMode)
	args := append([]string(nil), spec.args...)
	if spec.id == "claude" {
		if mArg := strings.TrimSpace(req.Model); mArg != "" && validAgentModelArg.MatchString(mArg) {
			args = append(args, "--model", mArg)
		}
	}
	extraEnv := append([]string(nil), spec.forcedEnv...)
	// API keys saved in the agent env file (the bridge's own environment
	// already reaches native agents through os.Environ).
	savedKeys := m.loadAgentEnvFile()
	for _, key := range specEnvKeys(spec) {
		if value := savedKeys[key]; value != "" && strings.TrimSpace(os.Getenv(key)) == "" {
			extraEnv = append(extraEnv, key+"="+value)
		}
	}
	var modeFilePath string

	// Mandatory permission gate extension for pi: refuse to start if it cannot
	// be written and SHA-256 verified!
	if spec.id == "pi" {
		extPath, extErr := ensurePiPermissionExtension(m.configDir)
		if extErr != nil {
			return nil, fmt.Errorf("refusing to start pi without permission gate extension: %w", extErr)
		}
		args = append(args, "--extension", extPath)
		modeDir := filepath.Join(m.configDir, "agent-modes")
		if mkErr := os.MkdirAll(modeDir, 0o700); mkErr != nil {
			return nil, fmt.Errorf("prepare pi permission mode directory: %w", mkErr)
		}
		modeFilePath = filepath.Join(modeDir, sid+".mode")
		if wErr := os.WriteFile(modeFilePath, []byte(permMode), 0o600); wErr != nil {
			return nil, fmt.Errorf("write pi permission mode file: %w", wErr)
		}
		extraEnv = append(extraEnv,
			"BLORPLE_PERMISSION_MODE="+permMode,
			"BLORPLE_PERMISSION_MODE_FILE="+modeFilePath,
		)
	}

	// Resolve binary dynamically across custom paths, user bin dirs (~/.opencode/bin,
	// ~/.local/bin, etc.), PATH, or Termux proot-distro fallback.
	resolved := m.resolveAgentBinary(spec)
	if !resolved.found {
		if modeFilePath != "" {
			_ = os.Remove(modeFilePath)
		}
		return nil, fmt.Errorf("%s (%s) is not installed on this device", spec.name, spec.binary)
	}
	if !resolved.runnable {
		if modeFilePath != "" {
			_ = os.Remove(modeFilePath)
		}
		return nil, fmt.Errorf("%s cannot run: %s", spec.name, resolved.diagnostic)
	}
	if spec.requiresAPIKey != "" && m.lookupAgentEnv(spec.requiresAPIKey) == "" && !agentSignedIn(spec, resolved) {
		if modeFilePath != "" {
			_ = os.Remove(modeFilePath)
		}
		return nil, fmt.Errorf("%s needs a sign-in (run: %s) or %s", spec.name, spec.signInCommand, spec.requiresAPIKey)
	}
	execBinary := resolved.execBinary
	execArgs := args
	if resolved.prootDistro == "" {
		bin, prefixArgs := scriptCommand(resolved.execBinary, mergePathEnv(os.Environ(), resolved.extraDirs...))
		execBinary = bin
		execArgs = append(prefixArgs, args...)
	}

	sess := &AgentSession{
		info: AgentSessionInfo{
			ID:             sid,
			AgentID:        spec.id,
			Name:           spec.name,
			Protocol:       spec.protocol,
			Cwd:            cwd,
			PermissionMode: permMode,
			Status:         "running",
			CreatedAt:      time.Now().UTC(),
		},
		modeFilePath: modeFilePath,
		maxFrames:    m.replayMaxFrames,
		maxBytes:     m.replayMaxBytes,
		subscribers:  make(map[chan AgentRelayFrame]struct{}),
		detachedAt:   time.Now(),
	}

	if req.EgressFilter && len(spec.allowedHosts) > 0 {
		proxy, proxyErr := StartEgressProxy(spec.allowedHosts, func(host string) {
			sess.appendFrame(AgentRelayFrame{
				Type: "egress_blocked",
				Host: host,
			})
		})
		if proxyErr == nil {
			sess.egressProxy = proxy
			sess.info.EgressProxyActive = true
			proxyURL := proxy.URL()
			extraEnv = append(extraEnv,
				"HTTP_PROXY="+proxyURL,
				"http_proxy="+proxyURL,
				"HTTPS_PROXY="+proxyURL,
				"https_proxy="+proxyURL,
				"NO_PROXY=127.0.0.1,localhost",
				"no_proxy=127.0.0.1,localhost",
			)
		}
	}

	extraEnv = append(extraEnv,
		"BLORPLE_AGENT_SESSION_ID="+sid,
		"BLORPLE_WORKSPACE="+cwd,
	)

	prootEnvPath := ""
	if resolved.prootDistro != "" {
		// The container starts with a clean environment: hand it the telemetry
		// switches, proxy, session variables and this agent's API keys.
		containerEnv := append([]string(nil), extraEnv...)
		for _, key := range specEnvKeys(spec) {
			if v := strings.TrimSpace(os.Getenv(key)); v != "" {
				containerEnv = append(containerEnv, key+"="+v)
			}
		}
		envPath, envErr := writeProotEnvFile(filepath.Join(m.configDir, "agent-env"), sid, containerEnv)
		if envErr != nil {
			_ = sess.Close()
			return nil, fmt.Errorf("prepare %s container environment: %w", spec.name, envErr)
		}
		prootEnvPath = envPath
		quoted := make([]string, 0, len(args)+1)
		for _, a := range append([]string{spec.binary}, args...) {
			quoted = append(quoted, shellSingleQuote(a))
		}
		execBinary = "proot-distro"
		execArgs = []string{
			"login", resolved.prootDistro, "--shared-tmp", "--work-dir", cwd, "--",
			"bash", "-lc",
			fmt.Sprintf(`. %[1]s; rm -f %[1]s; export PATH="%[2]s:$PATH"; exec %[3]s`,
				shellSingleQuote(envPath), prootAgentPath, strings.Join(quoted, " ")),
		}
	}

	cmd := exec.Command(execBinary, execArgs...)
	cmd.Dir = cwd
	cmd.Env = mergePathEnv(append(os.Environ(), extraEnv...), resolved.extraDirs...)
	configureExecProcessGroup(cmd)

	stdinPipe, err := cmd.StdinPipe()
	if err != nil {
		_ = sess.Close()
		return nil, err
	}
	stdoutPipe, err := cmd.StdoutPipe()
	if err != nil {
		_ = stdinPipe.Close()
		_ = sess.Close()
		return nil, err
	}
	stderrPipe, err := cmd.StderrPipe()
	if err != nil {
		_ = stdinPipe.Close()
		_ = stdoutPipe.Close()
		_ = sess.Close()
		return nil, err
	}

	if err := cmd.Start(); err != nil {
		if prootEnvPath != "" {
			_ = os.Remove(prootEnvPath)
		}
		_ = stdinPipe.Close()
		_ = stdoutPipe.Close()
		_ = stderrPipe.Close()
		_ = sess.Close()
		return nil, err
	}

	sess.cmd = cmd
	sess.stdin = stdinPipe

	m.mu.Lock()
	m.sessions[sid] = sess
	m.mu.Unlock()

	go m.pumpAgentSession(sess, stdoutPipe, stderrPipe)
	return sess, nil
}

// readLFLines reads strict LF-delimited records (never splitting on U+2028 or
// U+2029), strips an optional trailing CR, and handles lines up to agentMaxLineBytes.
func readLFLines(r io.Reader, onLine func(line string)) {
	br := bufio.NewReaderSize(r, 64*1024)
	var accum []byte
	for {
		chunk, err := br.ReadBytes('\n')
		if len(chunk) > 0 {
			if len(accum)+len(chunk) <= agentMaxLineBytes {
				accum = append(accum, chunk...)
			}
			if chunk[len(chunk)-1] == '\n' {
				line := strings.TrimSuffix(string(accum), "\n")
				line = strings.TrimSuffix(line, "\r")
				accum = accum[:0]
				onLine(line)
			}
		}
		if err != nil {
			if len(accum) > 0 {
				line := strings.TrimSuffix(string(accum), "\r")
				onLine(line)
			}
			return
		}
	}
}

func (m *AgentManager) pumpAgentSession(sess *AgentSession, stdout, stderr io.ReadCloser) {
	var wg sync.WaitGroup
	wg.Add(2)

	go func() {
		defer wg.Done()
		defer stdout.Close()
		readLFLines(stdout, func(line string) {
			// Never log relayed lines (may contain prompts, code, or private outputs).
			sess.appendFrame(AgentRelayFrame{
				Type: "line",
				Data: line,
			})
		})
	}()

	go func() {
		defer wg.Done()
		defer stderr.Close()
		readLFLines(stderr, func(line string) {
			if strings.TrimSpace(line) == "" {
				return
			}
			sess.appendFrame(AgentRelayFrame{
				Type: "stderr",
				Data: line,
			})
		})
	}()

	wg.Wait()
	err := sess.cmd.Wait()
	code := 0
	if err != nil {
		if exitErr, ok := err.(*exec.ExitError); ok {
			code = exitErr.ExitCode()
		} else {
			code = -1
		}
	}

	sess.mu.Lock()
	sess.info.Status = "exited"
	sess.info.ExitCode = &code
	sess.closed = true
	proxy := sess.egressProxy
	sess.egressProxy = nil
	modeFile := sess.modeFilePath
	sess.mu.Unlock()

	if proxy != nil {
		_ = proxy.Close()
	}
	if modeFile != "" {
		_ = os.Remove(modeFile)
	}

	sess.appendFrame(AgentRelayFrame{
		Type:     "exit",
		Status:   "exited",
		ExitCode: &code,
	})
}

func (m *AgentManager) Get(id string) (*AgentSession, bool) {
	m.mu.RLock()
	defer m.mu.RUnlock()
	s, ok := m.sessions[id]
	return s, ok
}

func (m *AgentManager) ListSessions() []AgentSessionInfo {
	m.mu.RLock()
	defer m.mu.RUnlock()
	out := make([]AgentSessionInfo, 0, len(m.sessions))
	for _, s := range m.sessions {
		out = append(out, s.Snapshot())
	}
	return out
}

func (m *AgentManager) Delete(id string) error {
	m.mu.Lock()
	sess, ok := m.sessions[id]
	if ok {
		delete(m.sessions, id)
	}
	m.mu.Unlock()
	if !ok {
		return errors.New("agent session not found")
	}
	return sess.Close()
}

const (
	// agentIdleEvictAfter is how long a session must have been idle before a
	// new session may take its slot. A client that drops briefly (app in the
	// background) reconnects well within it.
	agentIdleEvictAfter = 30 * time.Second
	// agentAbandonedAfter is how long an idle session is kept when nobody needs
	// its slot. It outlasts a night, because an agent may be waiting for an
	// answer from someone who is asleep.
	agentAbandonedAfter = 12 * time.Hour
)

// closeAbandoned closes every session that has been idle for
// agentAbandonedAfter and forgets finished ones of that age.
func (m *AgentManager) closeAbandoned(now time.Time) int {
	m.mu.Lock()
	var abandoned []*AgentSession
	for id, s := range m.sessions {
		if idle, _, ok := s.idleFor(now); ok && idle >= agentAbandonedAfter {
			abandoned = append(abandoned, s)
			delete(m.sessions, id)
		}
	}
	m.mu.Unlock()
	for _, s := range abandoned {
		_ = s.Close()
	}
	return len(abandoned)
}

// watchAbandoned runs closeAbandoned now and then until stop is closed.
func (m *AgentManager) watchAbandoned(stop <-chan struct{}) {
	ticker := time.NewTicker(10 * time.Minute)
	defer ticker.Stop()
	for {
		select {
		case <-stop:
			return
		case now := <-ticker.C:
			m.closeAbandoned(now)
		}
	}
}

// evictIdleSession closes the running session that has been idle longest, if
// one has been for agentIdleEvictAfter. Clients that quit
// without deleting their session (an app restart) would otherwise hold slots
// until the bridge restarts.
func (m *AgentManager) evictIdleSession(now time.Time) bool {
	m.mu.Lock()
	var victimID string
	var longest time.Duration
	for id, s := range m.sessions {
		if idle, running, ok := s.idleFor(now); ok && running && idle >= agentIdleEvictAfter && idle > longest {
			victimID, longest = id, idle
		}
	}
	victim := m.sessions[victimID]
	if victim != nil {
		delete(m.sessions, victimID)
	}
	m.mu.Unlock()
	if victim == nil {
		return false
	}
	_ = victim.Close()
	return true
}

func (m *AgentManager) ActiveCount() int {
	m.mu.RLock()
	defer m.mu.RUnlock()
	n := 0
	for _, s := range m.sessions {
		if s.Snapshot().Status == "running" {
			n++
		}
	}
	return n
}

func (m *AgentManager) CloseAll() {
	m.mu.Lock()
	all := make([]*AgentSession, 0, len(m.sessions))
	for _, s := range m.sessions {
		all = append(all, s)
	}
	m.sessions = make(map[string]*AgentSession)
	m.mu.Unlock()
	for _, s := range all {
		_ = s.Close()
	}
}

type wsAgentClientFrame struct {
	Type string `json:"type"` // "line" | "eof" | "kill"
	Data string `json:"data,omitempty"`
}

func serveAgentSessionWS(ws *WSConn, sess *AgentSession, after uint64) {
	defer ws.Close()
	gap, initial, ch, unsub := sess.Subscribe(after)
	defer unsub()

	sendFrame := func(frame AgentRelayFrame) error {
		b, err := json.Marshal(frame)
		if err != nil {
			return err
		}
		return ws.WriteText(string(b))
	}

	if gap != nil {
		if err := sendFrame(*gap); err != nil {
			return
		}
	}
	for _, f := range initial {
		if err := sendFrame(f); err != nil {
			return
		}
	}

	done := make(chan struct{})
	go func() {
		defer close(done)
		for frame := range ch {
			if err := sendFrame(frame); err != nil {
				return
			}
		}
	}()

	for {
		opcode, payload, err := ws.ReadMessage()
		if err != nil {
			break
		}
		if opcode != wsOpText && opcode != wsOpBinary {
			continue
		}
		var frame wsAgentClientFrame
		if json.Unmarshal(payload, &frame) == nil && frame.Type != "" {
			switch frame.Type {
			case "line":
				_ = sess.WriteLine(frame.Data)
			case "eof":
				_ = sess.CloseStdin()
			case "kill":
				_ = sess.Close()
			}
		} else if len(payload) > 0 {
			_ = sess.WriteLine(string(payload))
		}
	}
}
