package main

import (
	"bufio"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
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
	State           string   `json:"state"`   // "ready" | "sign_in_required" | "api_key_required" | "not_installed" | "unsupported_arch"
	Runtime         string   `json:"runtime"` // "native" | "proot_debian" | "avf_linux" | "unavailable"
	Arch            string   `json:"arch"`
	SupportedOnArch bool     `json:"supportedOnArch"`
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
	requiresAPIKey string // e.g., ANTHROPIC_API_KEY for Claude Agent
	credDirRel     string // checked ONLY with os.Stat (never opened/read)
	forcedEnv      []string
	installCommand string
	signInCommand  string
	telemetryNote  string
	docsURL        string
	privacyURL     string
	allowedHosts   []string
}

// Fixed, compile-time allow-list. The app sends only an agent ID — NEVER a
// command line — and NO skip-permissions flags are ever passed.
var allowedAgentSpecs = []agentAllowSpec{
	{
		id:             "agy",
		name:           "Antigravity",
		protocol:       "acp",
		binary:         "agy",
		args:           []string{"acp"},
		versionArgs:    []string{"--version"},
		requires64Bit:  true,
		credDirRel:     filepath.Join(".gemini", "antigravity-cli"),
		installCommand: "curl -fsSL https://antigravity.google/cli/install.sh | bash",
		signInCommand:  "agy acp --login",
		telemetryNote:  "Antigravity telemetry is controlled in /config inside agy. Prompts and code are sent to Google under Antigravity terms.",
		docsURL:        "https://antigravity.google/docs/cli/acp/",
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
		id:             "pi",
		name:           "pi",
		protocol:       "pi_rpc",
		binary:         "pi",
		args:           []string{"--mode", "rpc"},
		versionArgs:    []string{"--version"},
		requires64Bit:  false,
		credDirRel:     filepath.Join(".pi", "agent"),
		forcedEnv:      []string{"PI_OFFLINE=1"},
		installCommand: "pkg install -y nodejs git && npm install -g --ignore-scripts @earendil-works/pi-coding-agent",
		signInCommand:  "pi",
		telemetryNote:  "PI_OFFLINE=1 is set and analytics stay off by default. Prompts go to whichever provider you signed in to inside pi.",
		docsURL:        "https://docs.pi.dev/latest/termux",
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
		credDirRel:    ".codex",
		forcedEnv: []string{
			"CODEX_DISABLE_TELEMETRY=1",
		},
		installCommand: "npm install -g @openai/codex",
		signInCommand:  "codex login",
		telemetryNote:  "Set analytics.enabled = false, feedback.enabled = false, check_for_update_on_startup = false in ~/.codex/config.toml. Prompts go to OpenAI.",
		docsURL:        "https://developers.openai.com/siwc/token-sharing-open-source/codex-app-server",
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
		args:           []string{"-p", "--output-format", "stream-json", "--input-format", "stream-json", "--verbose"},
		versionArgs:    []string{"--version"},
		requires64Bit:  true,
		requiresGlibc:  true,
		requiresAPIKey: "ANTHROPIC_API_KEY",
		forcedEnv: []string{
			"CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1",
			"CLAUDE_CODE_DISABLE_OFFICIAL_MARKETPLACE_AUTOINSTALL=1",
			"ENABLE_CLAUDEAI_MCP_SERVERS=false",
		},
		installCommand: "npm install -g @anthropic-ai/claude-code",
		signInCommand:  "export ANTHROPIC_API_KEY=your_key_here",
		telemetryNote:  "Claude Agent uses your Anthropic API key only (no Claude.ai plan login). Non-essential traffic env switches are set; prompts go to Anthropic.",
		docsURL:        "https://code.claude.com/docs/en/headless",
		privacyURL:     "https://code.claude.com/docs/en/legal-and-compliance",
		allowedHosts: []string{
			"api.anthropic.com",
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
	s.mu.Unlock()

	unsubscribe = func() {
		s.mu.Lock()
		delete(s.subscribers, ch)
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

func (m *AgentManager) hasProotDebian() bool {
	if m.backend != "termux" {
		return false
	}
	if _, err := exec.LookPath("proot-distro"); err != nil {
		return false
	}
	home, _ := os.UserHomeDir()
	prefix := os.Getenv("PREFIX")
	for _, p := range []string{
		filepath.Join(prefix, "var", "lib", "proot-distro", "installed-rootfs", "debian"),
		filepath.Join(home, ".proot-distro", "debian"),
	} {
		if p != "" {
			if st, err := os.Stat(p); err == nil && st.IsDir() {
				return true
			}
		}
	}
	return false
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

	binPath, err := exec.LookPath(spec.binary)
	useProot := false
	if err != nil && spec.requiresGlibc && m.hasProotDebian() {
		useProot = true
		desc.Runtime = "proot_debian"
	} else if err != nil {
		desc.Installed = false
		desc.State = "not_installed"
		if spec.requiresGlibc && m.backend == "termux" {
			desc.Runtime = "unavailable"
		}
		return desc
	} else if m.backend == "avf_linux" {
		desc.Runtime = "avf_linux"
	}

	desc.Installed = true
	if useProot {
		desc.Version = probeCommandVersion("proot-distro", append([]string{"login", "debian", "--", spec.binary}, spec.versionArgs...)...)
		if desc.Version == "" {
			desc.Installed = false
			desc.State = "not_installed"
			return desc
		}
	} else {
		desc.Version = probeCommandVersion(binPath, spec.versionArgs...)
	}

	// API key check for Claude Agent (API key only — never Claude.ai plan login)
	if spec.requiresAPIKey != "" {
		if strings.TrimSpace(os.Getenv(spec.requiresAPIKey)) == "" {
			desc.State = "api_key_required"
			return desc
		}
		desc.State = "ready"
		return desc
	}

	// Credential directory existence check ONLY via os.Stat (never read/open/log contents!)
	if spec.credDirRel != "" {
		home, _ := os.UserHomeDir()
		if home != "" {
			if _, statErr := os.Stat(filepath.Join(home, spec.credDirRel)); statErr == nil {
				desc.State = "ready"
				return desc
			}
		}
		// Antigravity can also authenticate via GEMINI_API_KEY
		if spec.id == "agy" && strings.TrimSpace(os.Getenv("GEMINI_API_KEY")) != "" {
			desc.State = "ready"
			return desc
		}
		desc.State = "sign_in_required"
		return desc
	}

	desc.State = "ready"
	return desc
}

func probeCommandVersion(binary string, args ...string) string {
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, binary, args...)
	out, err := cmd.Output()
	if err != nil {
		return ""
	}
	line := strings.TrimSpace(string(out))
	if idx := strings.IndexByte(line, '\n'); idx >= 0 {
		line = strings.TrimSpace(line[:idx])
	}
	if len(line) > 80 {
		line = line[:80]
	}
	return line
}

func (m *AgentManager) ListAgents() []AgentDescriptor {
	specs := m.specs()
	out := make([]AgentDescriptor, 0, len(specs))
	for _, s := range specs {
		out = append(out, m.probeAgent(s))
	}
	return out
}

func (m *AgentManager) StartSession(agentID string, req StartAgentSessionRequest) (*AgentSession, error) {
	spec, ok := m.lookupSpec(agentID)
	if !ok {
		return nil, fmt.Errorf("agent %q is not in the bridge allow-list", agentID)
	}
	if spec.requires64Bit && !is64BitArch(runtime.GOARCH) {
		return nil, fmt.Errorf("agent %q requires a 64-bit CPU architecture (current: %s)", agentID, runtime.GOARCH)
	}
	if spec.requiresAPIKey != "" && strings.TrimSpace(os.Getenv(spec.requiresAPIKey)) == "" {
		return nil, fmt.Errorf("%s requires %s in your shell environment (API key only)", spec.name, spec.requiresAPIKey)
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
	extraEnv := append([]string(nil), spec.forcedEnv...)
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

	// Resolve binary (native or proot-distro Debian fallback for glibc binaries in Termux)
	execBinary := spec.binary
	execArgs := args
	if _, lookErr := exec.LookPath(spec.binary); lookErr != nil {
		if spec.requiresGlibc && m.hasProotDebian() {
			execBinary = "proot-distro"
			execArgs = append([]string{"login", "debian", "--shared-tmp", "--", spec.binary}, args...)
		} else {
			if modeFilePath != "" {
				_ = os.Remove(modeFilePath)
			}
			return nil, fmt.Errorf("%s (%s) is not installed on this device", spec.name, spec.binary)
		}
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
				"HTTPS_PROXY="+proxyURL,
				"https_proxy="+proxyURL,
				"NO_PROXY=127.0.0.1,localhost",
			)
		}
	}

	cmd := exec.Command(execBinary, execArgs...)
	cmd.Dir = cwd
	cmd.Env = append(os.Environ(), extraEnv...)
	cmd.Env = append(cmd.Env,
		"BLORPLE_AGENT_SESSION_ID="+sid,
		"BLORPLE_WORKSPACE="+cwd,
	)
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
