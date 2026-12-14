package main

import (
	"bufio"
	"context"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"regexp"
	"runtime"
	"strconv"
	"strings"
	"syscall"
	"time"

	"blorple-bridge/internal/ui"
)

var (
	userFacingCommands = []string{
		"start",
		"stop",
		"restart",
		"status",
		"logs",
		"pair",
		"agents",
		"update",
		"autostart",
		"doctor",
		"token",
		"uninstall",
		"help",
		"version",
	}

	allCommands = append(append([]string(nil), userFacingCommands...), "serve")

	setupVersionPattern = regexp.MustCompile(`(?m)^BRIDGE_VERSION="([0-9]+\.[0-9]+\.[0-9]+)"`)
)

// mainHelpText returns the exact plain-text CLI help specified in plan section B2,
// filling the version dynamically from bridgeVersion.
func mainHelpText() string {
	return ui.NewRenderer(ui.Options{Plain: true}).FormatHelp(bridgeVersion)
}

func commandHelpText(cmd string) (string, bool) {
	switch cmd {
	case "start":
		return `Start the bridge in the background.

Usage: blorple start [options]

Options:
  --port N          Loopback port on 127.0.0.1 (default: config or 8765)
  --workspace DIR   Workspace directory (default: ~/blorple_workspace)
  --backend NAME    Backend override (termux, avf_linux, linux, custom)
  --config-dir DIR  Config directory override

Example: blorple start --port 8765
`, true
	case "stop":
		return `Stop the running bridge gracefully (SIGTERM, then SIGKILL after 5 s).

Usage: blorple stop [options]

Options:
  --config-dir DIR  Config directory override

Example: blorple stop
`, true
	case "restart":
		return `Stop the bridge and start it again.

Usage: blorple restart [options]

Options:
  --port N          Loopback port on 127.0.0.1
  --workspace DIR   Workspace directory
  --backend NAME    Backend override
  --config-dir DIR  Config directory override

Example: blorple restart
`, true
	case "status":
		return `Show bridge status, PID, uptime, port, version, and active jobs/agents.

Usage: blorple status [options]

Options:
  --json            Print status as JSON
  --config-dir DIR  Config directory override

Example: blorple status
`, true
	case "logs":
		return `Show recent lines from bridge.log (or follow live with -f).

Usage: blorple logs [options]

Options:
  -f                Follow new log lines until Ctrl-C
  -n N              Number of lines to show (default: 100)
  --config-dir DIR  Config directory override

Example: blorple logs -f
`, true
	case "pair":
		return `Open Blorple with the pairing link and print manual pairing details (key masked).

Usage: blorple pair [options]

Options:
  --show-key        Show the full access key and pairing URI (do not share)
  --no-open         Do not invoke termux-open-url
  --config-dir DIR  Config directory override

Example: blorple pair
`, true
	case "agents":
		return `Add, update, or sign in to coding agents (same as setup.sh --agents-only).

Usage: blorple agents [setup options]

Options:
  --agents LIST     Comma-separated agent ids, "all", or "none"

Example: blorple agents --agents opencode,claude
`, true
	case "update":
		return `Download the latest setup script and update blorple-bridge (skips agents).

Usage: blorple update

Example: blorple update
`, true
	case "autostart":
		return `Enable or disable starting the bridge on phone boot (requires Termux:Boot).

Usage: blorple autostart <on|off>

Example: blorple autostart on
`, true
	case "doctor":
		return `Check PATH, version, port, token permissions, Termux tools, proot, agents, disk, and process count.

Usage: blorple doctor [options]

Options:
  --config-dir DIR  Config directory override

Example: blorple doctor
`, true
	case "token":
		return `Manage the bridge access key.

Usage: blorple token rotate [options]

Options:
  -y, --yes         Skip the confirmation prompt
  --config-dir DIR  Config directory override

Example: blorple token rotate
`, true
	case "uninstall":
		return `Stop the bridge and remove its binary, config, and boot script (keeps ~/blorple_workspace).

Usage: blorple uninstall [options]

Options:
  -y, --yes         Skip the confirmation prompt
  --config-dir DIR  Config directory override

Example: blorple uninstall
`, true
	case "help":
		return `Show the command list, or detailed help for one command.

Usage: blorple help [command]

Example: blorple help status
`, true
	case "version":
		return `Show the installed bridge version and whether a newer release is available.

Usage: blorple version

Example: blorple version
`, true
	case "serve":
		return `Run blorple-bridge in the foreground (used by "blorple start" and supervisors).

Usage: blorple serve [options]

Options:
  --port N              Loopback port on 127.0.0.1 (default: 8765)
  --token-file PATH     Mode-0600 Bearer token file
  --token TOKEN         Bearer token (deprecated; prefer --token-file)
  --workspace DIR       Root workspace directory
  --backend NAME        Backend override (termux | avf_linux | linux | custom)
  --max-sessions N      Maximum concurrent PTY sessions (default: 8)
  --max-jobs N          Maximum concurrent background jobs (default: 12)
  --allow-broad-storage Allow file tools outside the session workspace
  --config-dir DIR      Config directory override
  --log-file PATH       Write logs to PATH (rotated at 5 MiB)

Example: blorple serve --port 8765
`, true
	default:
		return "", false
	}
}

// damerauLevenshtein computes the optimal string alignment distance where
// adjacent character transpositions (e.g. "strat" -> "start", "stauts" -> "status")
// count as a single edit.
func damerauLevenshtein(a, b string) int {
	ra := []rune(strings.ToLower(a))
	rb := []rune(strings.ToLower(b))
	la, lb := len(ra), len(rb)
	if la == 0 {
		return lb
	}
	if lb == 0 {
		return la
	}
	d := make([][]int, la+1)
	for i := range d {
		d[i] = make([]int, lb+1)
		d[i][0] = i
	}
	for j := 0; j <= lb; j++ {
		d[0][j] = j
	}
	for i := 1; i <= la; i++ {
		for j := 1; j <= lb; j++ {
			cost := 0
			if ra[i-1] != rb[j-1] {
				cost = 1
			}
			m := d[i-1][j] + 1
			if ins := d[i][j-1] + 1; ins < m {
				m = ins
			}
			if sub := d[i-1][j-1] + cost; sub < m {
				m = sub
			}
			if i > 1 && j > 1 && ra[i-1] == rb[j-2] && ra[i-2] == rb[j-1] {
				if trans := d[i-2][j-2] + 1; trans < m {
					m = trans
				}
			}
			d[i][j] = m
		}
	}
	return d[la][lb]
}

func suggestCommand(input string) string {
	best := ""
	bestDist := 999
	for _, cmd := range allCommands {
		d := damerauLevenshtein(input, cmd)
		if d < bestDist {
			bestDist = d
			best = cmd
		}
	}
	maxDist := 2
	if len(best) >= 6 {
		maxDist = 3
	}
	if bestDist <= maxDist {
		return best
	}
	return ""
}

func compareSemver(a, b string) int {
	parse := func(s string) [3]int {
		s = strings.TrimPrefix(strings.TrimSpace(s), "v")
		if idx := strings.IndexByte(s, '-'); idx >= 0 {
			s = s[:idx]
		}
		parts := strings.Split(s, ".")
		var out [3]int
		for i := 0; i < 3 && i < len(parts); i++ {
			out[i], _ = strconv.Atoi(parts[i])
		}
		return out
	}
	pa, pb := parse(a), parse(b)
	for i := 0; i < 3; i++ {
		if pa[i] != pb[i] {
			if pa[i] > pb[i] {
				return 1
			}
			return -1
		}
	}
	return 0
}

type healthSnapshot struct {
	OK                  bool     `json:"ok"`
	Version             string   `json:"version"`
	PID                 int      `json:"pid"`
	Backend             string   `json:"backend"`
	OS                  string   `json:"os"`
	Arch                string   `json:"arch"`
	Hostname            string   `json:"hostname"`
	WorkspaceRoot       string   `json:"workspaceRoot"`
	WakeLockActive      bool     `json:"wakeLockActive"`
	ActiveSessions      int      `json:"activeSessions"`
	ActiveJobs          int      `json:"activeJobs"`
	ActiveAgents        int      `json:"activeAgents"`
	ProcessCount        int      `json:"processCount"`
	ProcessCountWarning string   `json:"processCountWarning"`
	UptimeSeconds       int64    `json:"uptimeSeconds"`
	Capabilities        []string `json:"capabilities"`
}

type cliApp struct {
	stdout io.Writer
	stderr io.Writer
	stdin  io.Reader

	configDir      string
	homeDir        string
	installDir     string
	executablePath string
	setupURL       string

	httpClient *http.Client

	// Platform/environment hooks (overridable in tests)
	renderer         *ui.Renderer
	forcePlain       bool
	isProot          func() bool
	isBridgePID      func(int) bool
	processAlive     func(int) bool
	terminatePID     func(int) error
	forceKillPID     func(int) error
	acquireWakeLock  func(backend string) bool
	releaseWakeLock  func(backend string) bool
	openURL          func(uri string) error
	lookPath         func(file string) (string, error)
	runInteractive   func(name string, args ...string) error
	freeDisk         func(path string) (uint64, error)
	checkRemoteVer   func() (string, error)
	procCount        func() int
	healthWaitMax    time.Duration
	stopWaitMax      time.Duration
	skipUpdateCheck  bool
	extraServeArgs   []string
	serveCommandPath string
	serveEnv         []string
}

func newDefaultCLIApp() *cliApp {
	homeDir, _ := os.UserHomeDir()
	execPath, _ := os.Executable()
	if resolved, err := filepath.EvalSymlinks(execPath); err == nil && resolved != "" {
		execPath = resolved
	}
	setupURL := strings.TrimSpace(os.Getenv("BLORPLE_UPDATE_URL"))
	if setupURL == "" {
		setupURL = defaultSetupURL
	}
	a := &cliApp{
		stdout:          os.Stdout,
		stderr:          os.Stderr,
		stdin:           os.Stdin,
		configDir:       defaultConfigDir(),
		homeDir:         homeDir,
		installDir:      filepath.Join(homeDir, ".local", "bin"),
		executablePath:  execPath,
		setupURL:        setupURL,
		httpClient:      &http.Client{Timeout: 2 * time.Second},
		isProot:         isRunningInsideProot,
		isBridgePID:     defaultIsBridgePID,
		processAlive:    osProcessAlive,
		terminatePID:    osTerminateBridgeProcess,
		forceKillPID:    osForceKillBridgeProcess,
		acquireWakeLock: tryAcquireWakeLock,
		releaseWakeLock: osTryReleaseWakeLock,
		openURL:         defaultTermuxOpenURL,
		lookPath:        exec.LookPath,
		freeDisk:        osFreeDiskBytes,
		procCount:       sameUIDProcessCount,
		healthWaitMax:   5 * time.Second,
		stopWaitMax:     5 * time.Second,
		skipUpdateCheck: os.Getenv("BLORPLE_NO_UPDATE_CHECK") == "1",
	}
	a.runInteractive = func(name string, args ...string) error {
		cmd := exec.Command(name, args...)
		cmd.Stdin = a.stdin
		cmd.Stdout = a.stdout
		cmd.Stderr = a.stderr
		return cmd.Run()
	}
	a.checkRemoteVer = a.fetchLatestBridgeVersion
	return a
}

func defaultIsBridgePID(pid int) bool {
	if runtime.GOOS == "windows" {
		return osProcessAlive(pid)
	}
	return isBridgeProcess(pid)
}

func defaultTermuxOpenURL(uri string) error {
	p, err := exec.LookPath("termux-open-url")
	if err != nil {
		return err
	}
	cmd := exec.Command(p, uri)
	cmd.Stdout = io.Discard
	cmd.Stderr = io.Discard
	return cmd.Run()
}

func (a *cliApp) resolveConfigDir(override string) string {
	if strings.TrimSpace(override) != "" {
		return strings.TrimSpace(override)
	}
	if a.configDir != "" {
		return a.configDir
	}
	return defaultConfigDir()
}

func (a *cliApp) fetchLatestBridgeVersion() (string, error) {
	if a.skipUpdateCheck {
		return "", nil
	}
	client := a.httpClient
	if client == nil {
		client = &http.Client{Timeout: 2 * time.Second}
	}
	req, err := http.NewRequest(http.MethodGet, a.setupURL, nil)
	if err != nil {
		return "", err
	}
	req.Header.Set("Range", "bytes=0-4095")
	resp, err := client.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK && resp.StatusCode != http.StatusPartialContent {
		return "", fmt.Errorf("HTTP %d", resp.StatusCode)
	}
	buf, err := io.ReadAll(io.LimitReader(resp.Body, 4096))
	if err != nil {
		return "", err
	}
	m := setupVersionPattern.FindSubmatch(buf)
	if len(m) < 2 {
		return "", nil
	}
	return string(m[1]), nil
}

func (a *cliApp) probeHealth(port int, token string) (*healthSnapshot, error) {
	client := a.httpClient
	if client == nil {
		client = &http.Client{Timeout: 2 * time.Second}
	}
	u := fmt.Sprintf("http://127.0.0.1:%d/v1/health", port)
	req, err := http.NewRequest(http.MethodGet, u, nil)
	if err != nil {
		return nil, err
	}
	if strings.TrimSpace(token) != "" {
		req.Header.Set("Authorization", "Bearer "+strings.TrimSpace(token))
	}
	resp, err := client.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("health HTTP %d", resp.StatusCode)
	}
	var snap healthSnapshot
	if err := json.NewDecoder(io.LimitReader(resp.Body, 64*1024)).Decode(&snap); err != nil {
		return nil, err
	}
	if !snap.OK {
		return nil, errors.New("bridge health returned ok=false")
	}
	return &snap, nil
}

func hasHelpFlag(args []string) bool {
	for _, arg := range args {
		if arg == "--" {
			return false
		}
		if arg == "-h" || arg == "--help" || arg == "-help" {
			return true
		}
	}
	return false
}

func (a *cliApp) uiRenderer(plainFlag bool) *ui.Renderer {
	if a.renderer != nil {
		if plainFlag && !a.renderer.Plain {
			cp := *a.renderer
			cp.Plain = true
			cp.Level = ui.ColorNone
			cp.Animated = false
			return &cp
		}
		return a.renderer
	}
	return ui.Detect(a.stdout, plainFlag || a.forcePlain)
}

func (a *cliApp) uiStderrRenderer(plainFlag bool) *ui.Renderer {
	if a.renderer != nil {
		cp := *a.renderer
		cp.Writer = a.stderr
		if plainFlag {
			cp.Plain = true
			cp.Level = ui.ColorNone
			cp.Animated = false
		}
		return &cp
	}
	return ui.Detect(a.stderr, plainFlag || a.forcePlain)
}

// Run dispatches CLI arguments and returns an exit code.
func (a *cliApp) Run(args []string) int {
	// Allow leading "--plain" before a subcommand (or alone) without breaking
	// flag-first "serve" backward compatibility (e.g. --port ...).
	if len(args) > 0 && args[0] == "--plain" {
		if len(args) == 1 || !strings.HasPrefix(args[1], "-") {
			a.forcePlain = true
			args = args[1:]
		}
	}

	if len(args) == 0 {
		fmt.Fprint(a.stdout, a.uiRenderer(false).FormatHelp(bridgeVersion))
		return 0
	}

	first := args[0]
	if first == "-h" || first == "--help" || first == "-help" {
		fmt.Fprint(a.stdout, a.uiRenderer(false).FormatHelp(bridgeVersion))
		return 0
	}
	if first == "--version" || first == "-version" {
		fmt.Fprintf(a.stdout, "blorple-bridge %s\n", bridgeVersion)
		return 0
	}
	// Backward compatibility: flag-first invocations mean "serve".
	if strings.HasPrefix(first, "-") {
		return a.cmdServe(args)
	}

	sub := strings.ToLower(first)
	rest := args[1:]

	if sub != "help" && hasHelpFlag(rest) {
		if text, ok := commandHelpText(sub); ok {
			fmt.Fprint(a.stdout, text)
			return 0
		}
	}

	switch sub {
	case "help":
		return a.cmdHelp(rest)
	case "version":
		return a.cmdVersion(rest)
	case "serve":
		return a.cmdServe(rest)
	case "start":
		return a.cmdStart(rest)
	case "stop":
		return a.cmdStop(rest)
	case "restart":
		return a.cmdRestart(rest)
	case "status":
		return a.cmdStatus(rest)
	case "logs":
		return a.cmdLogs(rest)
	case "pair":
		return a.cmdPair(rest)
	case "token":
		return a.cmdToken(rest)
	case "doctor":
		return a.cmdDoctor(rest)
	case "update":
		return a.cmdUpdate(rest)
	case "agents":
		return a.cmdAgents(rest)
	case "autostart":
		return a.cmdAutostart(rest)
	case "uninstall":
		return a.cmdUninstall(rest)
	default:
		rErr := a.uiStderrRenderer(false)
		if suggestion := suggestCommand(first); suggestion != "" {
			fmt.Fprintf(a.stderr, "%s\n\n", rErr.ErrorLine(fmt.Sprintf("Unknown command %q. Did you mean %q?", first, suggestion)))
		} else {
			fmt.Fprintf(a.stderr, "%s\n\n", rErr.ErrorLine(fmt.Sprintf("Unknown command %q.", first)))
		}
		fmt.Fprint(a.stderr, rErr.FormatHelp(bridgeVersion))
		return 2
	}
}

func (a *cliApp) cmdHelp(args []string) int {
	plain := false
	filtered := make([]string, 0, len(args))
	for _, arg := range args {
		if arg == "--plain" {
			plain = true
			continue
		}
		filtered = append(filtered, arg)
	}
	if len(filtered) == 0 || filtered[0] == "-h" || filtered[0] == "--help" {
		fmt.Fprint(a.stdout, a.uiRenderer(plain).FormatHelp(bridgeVersion))
		return 0
	}
	target := strings.ToLower(filtered[0])
	if text, ok := commandHelpText(target); ok {
		fmt.Fprint(a.stdout, text)
		return 0
	}
	rErr := a.uiStderrRenderer(plain)
	if suggestion := suggestCommand(filtered[0]); suggestion != "" {
		fmt.Fprintf(a.stderr, "%s\n\n", rErr.ErrorLine(fmt.Sprintf("Unknown command %q. Did you mean %q?", filtered[0], suggestion)))
	} else {
		fmt.Fprintf(a.stderr, "%s\n\n", rErr.ErrorLine(fmt.Sprintf("Unknown command %q.", filtered[0])))
	}
	fmt.Fprint(a.stderr, rErr.FormatHelp(bridgeVersion))
	return 2
}

func (a *cliApp) cmdVersion(args []string) int {
	fmt.Fprintf(a.stdout, "blorple-bridge %s\n", bridgeVersion)
	if a.checkRemoteVer != nil {
		if latest, err := a.checkRemoteVer(); err == nil && latest != "" {
			if compareSemver(latest, bridgeVersion) > 0 {
				fmt.Fprintf(a.stdout, "Update available: %s (run: blorple update)\n", latest)
			}
		}
	}
	return 0
}

func (a *cliApp) cmdServe(args []string) int {
	fs := flag.NewFlagSet("serve", flag.ContinueOnError)
	fs.SetOutput(a.stderr)

	var (
		port        int
		token       string
		tokenFile   string
		workspace   string
		backend     string
		configDir   string
		logFile     string
		maxSessions int
		maxJobs     int
		allowBroad  bool
		showVersion bool
	)

	fs.IntVar(&port, "port", 0, "Local loopback port to listen on (always bound to 127.0.0.1)")
	fs.StringVar(&token, "token", "", "256-bit Bearer authentication token (deprecated; prefer --token-file)")
	fs.StringVar(&tokenFile, "token-file", "", "Path to mode-0600 file containing the Bearer authentication token")
	fs.StringVar(&workspace, "workspace", "", "Root workspace directory for isolated sessions")
	fs.StringVar(&backend, "backend", "", "Runtime backend override (termux | avf_linux | linux | custom)")
	fs.StringVar(&configDir, "config-dir", "", "Config directory override")
	fs.StringVar(&logFile, "log-file", "", "Path to bridge log file (rotated at 5 MiB)")
	fs.IntVar(&maxSessions, "max-sessions", 8, "Maximum concurrent PTY sessions")
	fs.IntVar(&maxJobs, "max-jobs", 12, "Maximum concurrent background jobs")
	fs.BoolVar(&allowBroad, "allow-broad-storage", false, "Allow file tools outside the session workspace")
	fs.BoolVar(&showVersion, "version", false, "Print version and exit")

	if err := fs.Parse(args); err != nil {
		if errors.Is(err, flag.ErrHelp) {
			if text, ok := commandHelpText("serve"); ok {
				fmt.Fprint(a.stdout, text)
			}
			return 0
		}
		return 2
	}

	if showVersion {
		fmt.Fprintf(a.stdout, "blorple-bridge %s\n", bridgeVersion)
		return 0
	}

	if a.isProot != nil && a.isProot() {
		fmt.Fprintln(a.stderr, ErrRunningInsideProot.Error())
		return 1
	}

	tokenFileExplicit := false
	fs.Visit(func(f *flag.Flag) {
		if f.Name == "token-file" {
			tokenFileExplicit = true
		}
	})

	cfgDir := a.resolveConfigDir(configDir)
	cfg := loadBridgeConfig(cfgDir, a.homeDir)
	if port <= 0 {
		port = cfg.Port
	}
	if strings.TrimSpace(workspace) == "" {
		workspace = cfg.Workspace
	}
	if strings.TrimSpace(backend) == "" {
		backend = cfg.Backend
	}
	if backend == "" {
		backend = detectRuntimeBackend()
	}

	absWorkspace, err := filepath.Abs(workspace)
	if err != nil {
		fmt.Fprintf(a.stderr, "invalid workspace path: %v\n", err)
		return 1
	}
	if err := os.MkdirAll(absWorkspace, 0o755); err != nil {
		fmt.Fprintf(a.stderr, "cannot create workspace %s: %v\n", absWorkspace, err)
		return 1
	}
	if cfgDir == "" {
		cfgDir = filepath.Join(absWorkspace, ".blorple-bridge-runtime")
	}
	if !tokenFileExplicit && strings.TrimSpace(tokenFile) == "" {
		tokenFile = defaultTokenFile(cfgDir)
	}

	var rotLog *rotatingLogWriter
	logger := log.New(a.stderr, "", log.LstdFlags)
	if strings.TrimSpace(logFile) != "" {
		w, logErr := newRotatingLogWriter(logFile, defaultMaxLogBytes)
		if logErr != nil {
			fmt.Fprintf(a.stderr, "cannot open log file %s: %v\n", logFile, logErr)
			return 1
		}
		rotLog = w
		defer func() { _ = rotLog.Close() }()
		logger = log.New(rotLog, "", log.LstdFlags)
		log.SetOutput(rotLog)
	}

	resolvedToken, _, err := resolveBridgeToken(
		token,
		tokenFile,
		tokenFileExplicit,
		os.Getenv("BLORPLE_BRIDGE_TOKEN"),
		logger,
	)
	if err != nil {
		logger.Printf("[blorple-bridge] %v", err)
		fmt.Fprintf(a.stderr, "[blorple-bridge] %v\n", err)
		return 1
	}

	bridgeLock, err := acquireBridgeLockWait(defaultLockFile(cfgDir), 8*time.Second)
	if err != nil {
		logger.Printf("[blorple-bridge] %v", err)
		fmt.Fprintf(a.stderr, "[blorple-bridge] %v\n", err)
		return 1
	}
	defer func() { _ = bridgeLock.Release() }()

	pidPath := defaultPIDFile(cfgDir)
	_ = writePIDFile(pidPath, os.Getpid())
	defer removePIDFileIfMatches(pidPath, os.Getpid())

	wakeLock := false
	if a.acquireWakeLock != nil {
		wakeLock = a.acquireWakeLock(backend)
	}
	if wakeLock {
		defer func() {
			if a.releaseWakeLock != nil {
				a.releaseWakeLock(backend)
			}
		}()
	}

	bridge := NewBridgeServerWithConfigDir(resolvedToken, absWorkspace, cfgDir, backend, wakeLock, allowBroad, maxSessions, maxJobs)

	listenAddr := fmt.Sprintf("127.0.0.1:%d", port)
	listener, err := net.Listen("tcp4", listenAddr)
	if err != nil {
		logger.Printf("failed to bind %s: %v", listenAddr, err)
		fmt.Fprintf(a.stderr, "failed to bind %s: %v\n", listenAddr, err)
		return 1
	}

	httpServer := &http.Server{
		Handler:           bridge.Handler(),
		ReadHeaderTimeout: 10 * time.Second,
	}

	logger.Printf("[blorple-bridge] v%s listening on http://%s (backend=%s, workspace=%s, wakeLock=%v)",
		bridgeVersion, listener.Addr().String(), backend, absWorkspace, wakeLock)

	sigCh := make(chan os.Signal, 1)
	signal.Notify(sigCh, os.Interrupt, syscall.SIGTERM)
	defer signal.Stop(sigCh)
	go func() {
		<-sigCh
		logger.Println("[blorple-bridge] shutting down...")
		ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		_ = httpServer.Shutdown(ctx)
		bridge.Close()
		_ = bridgeLock.Release()
	}()

	if err := httpServer.Serve(listener); err != nil && err != http.ErrServerClosed {
		logger.Printf("server error: %v", err)
		fmt.Fprintf(a.stderr, "server error: %v\n", err)
		return 1
	}
	return 0
}

func (a *cliApp) cmdStart(args []string) int {
	fs := flag.NewFlagSet("start", flag.ContinueOnError)
	fs.SetOutput(a.stderr)
	var (
		portFlag      int
		workspaceFlag string
		backendFlag   string
		configDirFlag string
		plainFlag     bool
	)
	fs.IntVar(&portFlag, "port", 0, "Loopback port on 127.0.0.1")
	fs.StringVar(&workspaceFlag, "workspace", "", "Workspace directory")
	fs.StringVar(&backendFlag, "backend", "", "Backend override")
	fs.StringVar(&configDirFlag, "config-dir", "", "Config directory override")
	fs.BoolVar(&plainFlag, "plain", false, "Plain text output without color or animation")

	if err := fs.Parse(args); err != nil {
		return 2
	}
	r := a.uiRenderer(plainFlag)
	rErr := a.uiStderrRenderer(plainFlag)

	if a.isProot != nil && a.isProot() {
		fmt.Fprintln(a.stderr, ErrRunningInsideProot.Error())
		return 1
	}

	cfgDir := a.resolveConfigDir(configDirFlag)
	if err := os.MkdirAll(cfgDir, 0o700); err != nil {
		fmt.Fprintf(a.stderr, "Cannot create config directory %s: %v\n", cfgDir, err)
		return 1
	}

	// Serialize concurrent `blorple start` calls.
	startLock, err := acquireBridgeLockWait(defaultStartLockFile(cfgDir), 8*time.Second)
	if err != nil {
		fmt.Fprintf(a.stderr, "Another start is already in progress: %v\n", err)
		return 1
	}
	defer func() { _ = startLock.Release() }()

	cfg := loadBridgeConfig(cfgDir, a.homeDir)
	if portFlag > 0 {
		cfg.Port = portFlag
	}
	if strings.TrimSpace(workspaceFlag) != "" {
		cfg.Workspace = strings.TrimSpace(workspaceFlag)
	}
	if strings.TrimSpace(backendFlag) != "" {
		cfg.Backend = strings.TrimSpace(backendFlag)
	}
	if cfg.Port <= 0 || cfg.Port > 65535 {
		fmt.Fprintf(a.stderr, "Invalid port: %d\n", cfg.Port)
		return 2
	}
	if cfg.Backend == "" {
		cfg.Backend = detectRuntimeBackend()
	}
	cfg.Version = bridgeVersion

	tokPath := defaultTokenFile(cfgDir)
	token, created, err := loadOrCreateTokenFile(tokPath)
	if err != nil {
		fmt.Fprintf(a.stderr, "%v\n", err)
		return 1
	}
	if created {
		fmt.Fprintln(a.stdout, r.WarnLine("New access key created. Run `blorple pair`."))
	}

	pidPath := defaultPIDFile(cfgDir)
	lockPath := defaultLockFile(cfgDir)

	// Check existing lock and PID file.
	lockHeld, lockPID, _ := IsBridgeLockHeld(lockPath)
	filePID := readPIDFromFile(pidPath)
	candidatePID := lockPID
	if candidatePID <= 0 {
		candidatePID = filePID
	}

	if candidatePID > 0 {
		alive := a.processAlive != nil && a.processAlive(candidatePID)
		isBridge := alive && (lockHeld || (a.isBridgePID != nil && a.isBridgePID(candidatePID)))
		if isBridge {
			if snap, hErr := a.probeHealth(cfg.Port, token); hErr == nil && snap.OK {
				fmt.Fprintln(a.stdout, r.SuccessLine(fmt.Sprintf("Already running on 127.0.0.1:%d (PID %d)", cfg.Port, candidatePID)))
				return 0
			}
		}
		if !alive || !isBridge {
			_ = os.Remove(pidPath)
		}
	}

	// Check if a bridge is already answering on the port (e.g. lost PID file).
	if snap, hErr := a.probeHealth(cfg.Port, token); hErr == nil && snap.OK {
		if snap.PID > 0 {
			_ = writePIDFile(pidPath, snap.PID)
			fmt.Fprintln(a.stdout, r.SuccessLine(fmt.Sprintf("Already running on 127.0.0.1:%d (PID %d)", cfg.Port, snap.PID)))
		} else {
			fmt.Fprintln(a.stdout, r.SuccessLine(fmt.Sprintf("Already running on 127.0.0.1:%d", cfg.Port)))
		}
		return 0
	}

	// Verify port is free (not held by an unrelated program).
	addr := fmt.Sprintf("127.0.0.1:%d", cfg.Port)
	probeLn, bindErr := net.Listen("tcp4", addr)
	if bindErr != nil {
		fmt.Fprintln(a.stderr, rErr.ErrorLine(fmt.Sprintf("Port %d on 127.0.0.1 is already in use by another program. Stop it or run: blorple start --port %d", cfg.Port, cfg.Port+1)))
		return 1
	}
	_ = probeLn.Close()

	if err := saveBridgeConfig(cfgDir, cfg); err != nil {
		fmt.Fprintf(a.stderr, "Cannot save config: %v\n", err)
		return 1
	}

	if a.acquireWakeLock != nil && a.acquireWakeLock(cfg.Backend) {
		_ = os.WriteFile(defaultWakeLockMarker(cfgDir), []byte("1\n"), 0o600)
	}

	logPath := defaultLogFile(cfgDir)
	_ = rotateLogIfNeeded(logPath, defaultMaxLogBytes)

	binPath := a.serveCommandPath
	if binPath == "" {
		binPath = a.executablePath
	}
	if binPath == "" {
		fmt.Fprintln(a.stderr, "Cannot locate blorple-bridge binary.")
		return 1
	}

	cmdArgs := []string{
		"serve",
		"--port", strconv.Itoa(cfg.Port),
		"--token-file", tokPath,
		"--workspace", cfg.Workspace,
		"--backend", cfg.Backend,
		"--config-dir", cfgDir,
		"--log-file", logPath,
	}
	if len(a.extraServeArgs) > 0 {
		cmdArgs = append(append([]string(nil), a.extraServeArgs...), cmdArgs...)
	}

	cmd := exec.Command(binPath, cmdArgs...)
	if len(a.serveEnv) > 0 {
		cmd.Env = append(os.Environ(), a.serveEnv...)
	}
	configureDetachedCmd(cmd)
	cmd.Stdin = nil
	cmd.Stdout = nil
	cmd.Stderr = nil

	if err := cmd.Start(); err != nil {
		fmt.Fprintf(a.stderr, "Failed to start bridge: %v\n", err)
		return 1
	}
	childPID := cmd.Process.Pid
	_ = writePIDFile(pidPath, childPID)

	exitCh := make(chan error, 1)
	go func() {
		exitCh <- cmd.Wait()
	}()

	waitMax := a.healthWaitMax
	if waitMax <= 0 {
		waitMax = 5 * time.Second
	}
	sp := r.StartSpinner("Starting bridge")
	defer sp.Stop()

	deadline := time.Now().Add(waitMax)
	for time.Now().Before(deadline) {
		select {
		case waitErr := <-exitCh:
			sp.Stop()
			_ = os.Remove(pidPath)
			fmt.Fprintln(a.stderr, rErr.ErrorLine(fmt.Sprintf("Bridge exited before becoming healthy (%v). Check `blorple logs`.", waitErr)))
			return 1
		default:
		}
		if snap, hErr := a.probeHealth(cfg.Port, token); hErr == nil && snap.OK {
			sp.Stop()
			if snap.PID > 0 {
				_ = writePIDFile(pidPath, snap.PID)
			}
			fmt.Fprintln(a.stdout, r.SuccessLine(fmt.Sprintf("Running on 127.0.0.1:%d", cfg.Port)))
			return 0
		}
		time.Sleep(100 * time.Millisecond)
	}

	sp.Stop()
	fmt.Fprintln(a.stderr, rErr.ErrorLine(fmt.Sprintf("Bridge started (PID %d) but did not answer /v1/health within %s. Check `blorple logs`.", childPID, waitMax.Round(time.Second))))
	return 1
}

func (a *cliApp) cmdStop(args []string) int {
	fs := flag.NewFlagSet("stop", flag.ContinueOnError)
	fs.SetOutput(a.stderr)
	var (
		configDirFlag string
		plainFlag     bool
	)
	fs.StringVar(&configDirFlag, "config-dir", "", "Config directory override")
	fs.BoolVar(&plainFlag, "plain", false, "Plain text output without color or animation")
	if err := fs.Parse(args); err != nil {
		return 2
	}
	r := a.uiRenderer(plainFlag)
	rErr := a.uiStderrRenderer(plainFlag)

	cfgDir := a.resolveConfigDir(configDirFlag)
	cfg := loadBridgeConfig(cfgDir, a.homeDir)
	pidPath := defaultPIDFile(cfgDir)
	lockPath := defaultLockFile(cfgDir)
	tokPath := defaultTokenFile(cfgDir)
	wakeMarker := defaultWakeLockMarker(cfgDir)

	releaseWake := func() {
		if _, err := os.Stat(wakeMarker); err == nil {
			if a.releaseWakeLock != nil {
				a.releaseWakeLock(cfg.Backend)
			}
			_ = os.Remove(wakeMarker)
		}
	}

	lockHeld, lockPID, _ := IsBridgeLockHeld(lockPath)
	filePID := readPIDFromFile(pidPath)

	targetPID := 0
	fromLock := false
	if lockHeld && lockPID > 0 {
		targetPID = lockPID
		fromLock = true
	} else if filePID > 0 {
		targetPID = filePID
	}

	// If no PID file/lock PID, check authenticated /v1/health for a bridge whose PID file was lost.
	if targetPID <= 0 {
		if token, readErr := readExistingToken(tokPath); readErr == nil && token != "" {
			if snap, hErr := a.probeHealth(cfg.Port, token); hErr == nil && snap.OK {
				if snap.PID > 0 {
					targetPID = snap.PID
				} else {
					fmt.Fprintf(a.stderr, "Bridge is running on 127.0.0.1:%d without a PID file; stop it manually.\n", cfg.Port)
					return 1
				}
			}
		}
	}

	if targetPID <= 0 {
		_ = os.Remove(pidPath)
		releaseWake()
		fmt.Fprintln(a.stdout, "Bridge is not running.")
		return 0
	}

	if a.processAlive != nil && !a.processAlive(targetPID) {
		_ = os.Remove(pidPath)
		releaseWake()
		fmt.Fprintln(a.stdout, "Bridge is not running (removed stale PID file).")
		return 0
	}

	// Refuse to kill a reused PID belonging to another program.
	if !fromLock && a.isBridgePID != nil && !a.isBridgePID(targetPID) {
		_ = os.Remove(pidPath)
		releaseWake()
		fmt.Fprintf(a.stdout, "Bridge is not running (PID %d belongs to another process; removed stale PID file).\n", targetPID)
		return 0
	}

	if err := a.terminatePID(targetPID); err != nil {
		if errors.Is(err, ErrPIDNotBridge) {
			_ = os.Remove(pidPath)
			releaseWake()
			fmt.Fprintf(a.stdout, "Bridge is not running (PID %d belongs to another process; removed stale PID file).\n", targetPID)
			return 0
		}
		fmt.Fprintln(a.stderr, rErr.ErrorLine(fmt.Sprintf("Failed to stop bridge (PID %d): %v", targetPID, err)))
		return 1
	}

	sp := r.StartSpinner("Stopping bridge")
	defer sp.Stop()

	waitMax := a.stopWaitMax
	if waitMax <= 0 {
		waitMax = 5 * time.Second
	}
	deadline := time.Now().Add(waitMax)
	exited := false
	for time.Now().Before(deadline) {
		alive := a.processAlive != nil && a.processAlive(targetPID)
		held, _, _ := IsBridgeLockHeld(lockPath)
		if !alive && !held {
			exited = true
			break
		}
		time.Sleep(100 * time.Millisecond)
	}

	if !exited {
		_ = a.forceKillPID(targetPID)
		killDeadline := time.Now().Add(2 * time.Second)
		for time.Now().Before(killDeadline) {
			if a.processAlive == nil || !a.processAlive(targetPID) {
				break
			}
			time.Sleep(100 * time.Millisecond)
		}
	}

	sp.Stop()
	_ = os.Remove(pidPath)
	releaseWake()
	fmt.Fprintln(a.stdout, r.SuccessLine("Bridge stopped."))
	return 0
}

func (a *cliApp) cmdRestart(args []string) int {
	// Extract --config-dir if present for stop, while forwarding all args to start.
	var stopArgs []string
	for i := 0; i < len(args); i++ {
		if args[i] == "--config-dir" && i+1 < len(args) {
			stopArgs = append(stopArgs, "--config-dir", args[i+1])
			i++
		} else if strings.HasPrefix(args[i], "--config-dir=") {
			stopArgs = append(stopArgs, args[i])
		}
	}
	if code := a.cmdStop(stopArgs); code != 0 {
		return code
	}
	return a.cmdStart(args)
}

func readExistingToken(tokPath string) (string, error) {
	info, err := os.Stat(tokPath)
	if err != nil {
		return "", err
	}
	if info.IsDir() {
		return "", fmt.Errorf("token path %s is a directory", tokPath)
	}
	if err := checkTokenFilePermissions(tokPath, info.Mode().Perm()); err != nil {
		return "", err
	}
	data, err := os.ReadFile(tokPath)
	if err != nil {
		return "", err
	}
	return strings.TrimSpace(string(data)), nil
}

func formatUptime(sec int64) string {
	if sec < 0 {
		sec = 0
	}
	d := time.Duration(sec) * time.Second
	if d < time.Minute {
		return fmt.Sprintf("%ds", sec)
	}
	if d < time.Hour {
		return fmt.Sprintf("%dm %ds", sec/60, sec%60)
	}
	hours := sec / 3600
	mins := (sec % 3600) / 60
	if hours < 24 {
		return fmt.Sprintf("%dh %dm", hours, mins)
	}
	days := hours / 24
	hours = hours % 24
	return fmt.Sprintf("%dd %dh", days, hours)
}

func (a *cliApp) cmdStatus(args []string) int {
	fs := flag.NewFlagSet("status", flag.ContinueOnError)
	fs.SetOutput(a.stderr)
	var (
		asJSON        bool
		plainFlag     bool
		configDirFlag string
	)
	fs.BoolVar(&asJSON, "json", false, "Print status as JSON")
	fs.BoolVar(&plainFlag, "plain", false, "Plain text output without color or animation")
	fs.StringVar(&configDirFlag, "config-dir", "", "Config directory override")
	if err := fs.Parse(args); err != nil {
		return 2
	}
	r := a.uiRenderer(plainFlag)

	cfgDir := a.resolveConfigDir(configDirFlag)
	cfg := loadBridgeConfig(cfgDir, a.homeDir)
	pidPath := defaultPIDFile(cfgDir)
	lockPath := defaultLockFile(cfgDir)
	tokPath := defaultTokenFile(cfgDir)

	lockHeld, lockPID, _ := IsBridgeLockHeld(lockPath)
	pid := lockPID
	if pid <= 0 {
		pid = readPIDFromFile(pidPath)
	}
	pidAlive := pid > 0 && a.processAlive != nil && a.processAlive(pid)
	if pidAlive && !lockHeld && a.isBridgePID != nil && !a.isBridgePID(pid) {
		pidAlive = false
		pid = 0
	}

	token, _ := readExistingToken(tokPath)
	snap, healthErr := a.probeHealth(cfg.Port, token)
	running := snap != nil && snap.OK
	if running && snap.PID > 0 {
		pid = snap.PID
	}

	latestVersion := ""
	updateAvailable := false
	if a.checkRemoteVer != nil {
		if latest, err := a.checkRemoteVer(); err == nil && latest != "" {
			latestVersion = latest
			curVer := bridgeVersion
			if snap != nil && snap.Version != "" {
				curVer = snap.Version
			}
			updateAvailable = compareSemver(latest, curVer) > 0
		}
	}

	if asJSON {
		out := map[string]any{
			"running":         running,
			"pid":             pid,
			"port":            cfg.Port,
			"host":            "127.0.0.1",
			"version":         bridgeVersion,
			"backend":         cfg.Backend,
			"updateAvailable": updateAvailable,
		}
		if latestVersion != "" {
			out["latestVersion"] = latestVersion
		}
		if snap != nil {
			out["version"] = snap.Version
			out["backend"] = snap.Backend
			out["uptimeSeconds"] = snap.UptimeSeconds
			out["health"] = "ok"
			out["activeJobs"] = snap.ActiveJobs
			out["activeAgents"] = snap.ActiveAgents
			out["activeSessions"] = snap.ActiveSessions
			out["wakeLockActive"] = snap.WakeLockActive
			out["processCount"] = snap.ProcessCount
		} else {
			out["health"] = "unreachable"
		}
		enc := json.NewEncoder(a.stdout)
		enc.SetIndent("", "  ")
		_ = enc.Encode(out)
		if !running {
			return 1
		}
		return 0
	}

	view := ui.StatusView{
		Running:         running,
		PID:             pid,
		PIDAlive:        pidAlive,
		Port:            cfg.Port,
		Version:         bridgeVersion,
		LatestVersion:   latestVersion,
		UpdateAvailable: updateAvailable,
		Backend:         cfg.Backend,
	}
	if healthErr != nil {
		view.HealthErr = healthErr.Error()
	}
	if snap != nil {
		if snap.Version != "" {
			view.Version = snap.Version
		}
		view.Uptime = formatUptime(snap.UptimeSeconds)
		view.ActiveJobs = snap.ActiveJobs
		view.ActiveAgents = snap.ActiveAgents
		view.WakeLockActive = snap.WakeLockActive
		if snap.Backend != "" {
			view.Backend = snap.Backend
		}
	}
	fmt.Fprint(a.stdout, r.FormatStatus(view))
	if !running {
		return 1
	}
	return 0
}

func (a *cliApp) cmdLogs(args []string) int {
	fs := flag.NewFlagSet("logs", flag.ContinueOnError)
	fs.SetOutput(a.stderr)
	var (
		follow        bool
		lines         int
		plainFlag     bool
		configDirFlag string
	)
	fs.BoolVar(&follow, "f", false, "Follow new log lines")
	fs.IntVar(&lines, "n", 100, "Number of lines to display")
	fs.BoolVar(&plainFlag, "plain", false, "Plain text output without color")
	fs.StringVar(&configDirFlag, "config-dir", "", "Config directory override")
	if err := fs.Parse(args); err != nil {
		return 2
	}
	if lines < 0 {
		lines = 100
	}
	r := a.uiRenderer(plainFlag)

	cfgDir := a.resolveConfigDir(configDirFlag)
	logPath := defaultLogFile(cfgDir)

	data, err := os.ReadFile(logPath)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			fmt.Fprintf(a.stderr, "No log file yet at %s\n", logPath)
			return 1
		}
		fmt.Fprintf(a.stderr, "Cannot read log file: %v\n", err)
		return 1
	}

	allLines := strings.Split(strings.TrimRight(string(data), "\n"), "\n")
	if len(data) > 0 {
		start := 0
		if lines > 0 && len(allLines) > lines {
			start = len(allLines) - lines
		}
		if lines > 0 {
			for _, ln := range allLines[start:] {
				fmt.Fprintln(a.stdout, r.FormatLogLine(ln))
			}
		}
	}

	if !follow {
		return 0
	}

	f, err := os.Open(logPath)
	if err != nil {
		fmt.Fprintf(a.stderr, "Cannot follow log file: %v\n", err)
		return 1
	}
	defer f.Close()
	offset := int64(len(data))
	_, _ = f.Seek(offset, io.SeekStart)

	sigCh := make(chan os.Signal, 1)
	signal.Notify(sigCh, os.Interrupt, syscall.SIGTERM)
	defer signal.Stop(sigCh)

	buf := make([]byte, 4096)
	var pending string
	for {
		select {
		case <-sigCh:
			if pending != "" {
				fmt.Fprintln(a.stdout, r.FormatLogLine(pending))
			}
			return 0
		default:
		}
		n, rErr := f.Read(buf)
		if n > 0 {
			offset += int64(n)
			if r.Level == ui.ColorNone {
				_, _ = a.stdout.Write(buf[:n])
			} else {
				pending += string(buf[:n])
				for {
					idx := strings.IndexByte(pending, '\n')
					if idx < 0 {
						break
					}
					fmt.Fprintln(a.stdout, r.FormatLogLine(pending[:idx]))
					pending = pending[idx+1:]
				}
			}
			continue
		}
		if rErr != nil && !errors.Is(rErr, io.EOF) {
			return 1
		}
		// Detect rotation/truncation.
		if info, sErr := os.Stat(logPath); sErr == nil && info.Size() < offset {
			_ = f.Close()
			nf, oErr := os.Open(logPath)
			if oErr == nil {
				f = nf
				offset = 0
				continue
			}
		}
		time.Sleep(250 * time.Millisecond)
	}
}

func buildPairURI(port int, token, backend, deviceName string) string {
	v := url.Values{}
	v.Set("host", "127.0.0.1")
	v.Set("port", strconv.Itoa(port))
	v.Set("token", token)
	v.Set("backend", backend)
	v.Set("name", deviceName)
	return "blorple://pair?" + v.Encode()
}

func defaultDeviceLabel(backend string) string {
	switch backend {
	case "termux":
		return "Termux · This phone"
	case "avf_linux":
		return "Android Linux (AVF)"
	default:
		host, _ := os.Hostname()
		if host != "" {
			return "Linux · " + host
		}
		return "Local Bridge"
	}
}

func (a *cliApp) cmdPair(args []string) int {
	fs := flag.NewFlagSet("pair", flag.ContinueOnError)
	fs.SetOutput(a.stderr)
	var (
		showKey       bool
		noOpen        bool
		plainFlag     bool
		configDirFlag string
	)
	fs.BoolVar(&showKey, "show-key", false, "Print full access key and pairing URI")
	fs.BoolVar(&noOpen, "no-open", false, "Do not automatically open Blorple")
	fs.BoolVar(&plainFlag, "plain", false, "Plain text output without color")
	fs.StringVar(&configDirFlag, "config-dir", "", "Config directory override")
	if err := fs.Parse(args); err != nil {
		return 2
	}
	r := a.uiRenderer(plainFlag)

	cfgDir := a.resolveConfigDir(configDirFlag)
	cfg := loadBridgeConfig(cfgDir, a.homeDir)
	tokPath := defaultTokenFile(cfgDir)

	token, created, err := loadOrCreateTokenFile(tokPath)
	if err != nil {
		fmt.Fprintf(a.stderr, "%v\n", err)
		return 1
	}
	if created {
		fmt.Fprintln(a.stdout, r.WarnLine("New access key created."))
	}

	uri := buildPairURI(cfg.Port, token, cfg.Backend, defaultDeviceLabel(cfg.Backend))

	opened := false
	if !noOpen && cfg.Backend == "termux" && a.openURL != nil {
		if err := a.openURL(uri); err == nil {
			opened = true
		}
	}

	if opened {
		fmt.Fprintln(a.stdout, r.SuccessLine("Opened Blorple for pairing."))
	}
	fmt.Fprintf(a.stdout, "%s127.0.0.1\n", r.Muted("Host:  "))
	fmt.Fprintf(a.stdout, "%s%d\n", r.Muted("Port:  "), cfg.Port)
	if showKey {
		fmt.Fprintln(a.stdout, r.WarnLine("Warning: do not share this key or link; it grants shell access on this device."))
		fmt.Fprintf(a.stdout, "%s%s\n", r.Muted("Key:   "), token)
		fmt.Fprintf(a.stdout, "%s%s\n", r.Muted("URI:   "), uri)
	} else {
		fmt.Fprintf(a.stdout, "%s%s %s\n", r.Muted("Key:   "), maskToken(token), r.Muted("(hidden; run `blorple pair --show-key` to view)"))
	}
	return 0
}

func (a *cliApp) confirmPrompt(question string) bool {
	fmt.Fprintf(a.stdout, "%s [y/N]: ", question)
	reader := bufio.NewReader(a.stdin)
	line, err := reader.ReadString('\n')
	if err != nil && len(line) == 0 {
		return false
	}
	ans := strings.ToLower(strings.TrimSpace(line))
	return ans == "y" || ans == "yes"
}

func (a *cliApp) cmdToken(args []string) int {
	if len(args) == 0 || hasHelpFlag(args) {
		if text, ok := commandHelpText("token"); ok {
			fmt.Fprint(a.stdout, text)
		}
		if len(args) == 0 {
			return 2
		}
		return 0
	}
	if strings.ToLower(args[0]) != "rotate" {
		fmt.Fprintf(a.stderr, "Unknown token subcommand %q. Expected: blorple token rotate\n", args[0])
		return 2
	}

	fs := flag.NewFlagSet("token rotate", flag.ContinueOnError)
	fs.SetOutput(a.stderr)
	var (
		yes           bool
		configDirFlag string
	)
	fs.BoolVar(&yes, "yes", false, "Skip confirmation")
	fs.BoolVar(&yes, "y", false, "Skip confirmation")
	fs.StringVar(&configDirFlag, "config-dir", "", "Config directory override")
	if err := fs.Parse(args[1:]); err != nil {
		return 2
	}

	if !yes {
		if !a.confirmPrompt("Rotate access key? Existing Blorple pairings will stop working until you pair again.") {
			fmt.Fprintln(a.stdout, "Cancelled. Access key unchanged.")
			return 0
		}
	}

	cfgDir := a.resolveConfigDir(configDirFlag)
	cfg := loadBridgeConfig(cfgDir, a.homeDir)
	tokPath := defaultTokenFile(cfgDir)
	lockPath := defaultLockFile(cfgDir)

	wasRunning := false
	if held, _, _ := IsBridgeLockHeld(lockPath); held {
		wasRunning = true
	} else if oldTok, err := readExistingToken(tokPath); err == nil && oldTok != "" {
		if snap, hErr := a.probeHealth(cfg.Port, oldTok); hErr == nil && snap.OK {
			wasRunning = true
		}
	}

	var cfgArgs []string
	if configDirFlag != "" {
		cfgArgs = []string{"--config-dir", configDirFlag}
	}
	if wasRunning {
		if code := a.cmdStop(cfgArgs); code != 0 {
			return code
		}
	}

	newTok := "blrp_" + randomHex(32)
	if err := writeTokenFileAtomic(tokPath, newTok); err != nil {
		fmt.Fprintf(a.stderr, "Failed to write new access key: %v\n", err)
		return 1
	}
	fmt.Fprintln(a.stdout, "Access key rotated.")

	if wasRunning {
		if code := a.cmdStart(cfgArgs); code != 0 {
			return code
		}
	}
	return a.cmdPair(cfgArgs)
}

func (a *cliApp) cmdAutostart(args []string) int {
	if len(args) != 1 {
		fmt.Fprintln(a.stderr, "Usage: blorple autostart <on|off>")
		return 2
	}
	action := strings.ToLower(strings.TrimSpace(args[0]))
	bootDir := filepath.Join(a.homeDir, ".termux", "boot")
	bootScript := filepath.Join(bootDir, "blorple-bridge")

	switch action {
	case "on":
		if err := os.MkdirAll(bootDir, 0o700); err != nil {
			fmt.Fprintf(a.stderr, "Cannot create %s: %v\n", bootDir, err)
			return 1
		}
		script := fmt.Sprintf("#!%s\ntermux-wake-lock 2>/dev/null || true\n\"$HOME/.local/bin/blorple\" start\n", osShellForBootScript())
		if err := os.WriteFile(bootScript, []byte(script), 0o700); err != nil {
			fmt.Fprintf(a.stderr, "Cannot write %s: %v\n", bootScript, err)
			return 1
		}
		fmt.Fprintf(a.stdout, "Autostart enabled (%s).\n", bootScript)
		fmt.Fprintln(a.stdout, "Note: install and open the Termux:Boot app once, and set its battery to Unrestricted.")
		return 0
	case "off":
		if err := os.Remove(bootScript); err != nil && !errors.Is(err, os.ErrNotExist) {
			fmt.Fprintf(a.stderr, "Cannot remove %s: %v\n", bootScript, err)
			return 1
		}
		fmt.Fprintln(a.stdout, "Autostart disabled.")
		return 0
	default:
		fmt.Fprintf(a.stderr, "Unknown option %q. Usage: blorple autostart <on|off>\n", args[0])
		return 2
	}
}

func (a *cliApp) downloadSetupScript(destPath string) error {
	client := a.httpClient
	if client == nil {
		client = &http.Client{Timeout: 30 * time.Second}
	}
	req, err := http.NewRequest(http.MethodGet, a.setupURL, nil)
	if err != nil {
		return err
	}
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("download failed: HTTP %d", resp.StatusCode)
	}
	data, err := io.ReadAll(io.LimitReader(resp.Body, 2*1024*1024))
	if err != nil {
		return err
	}
	if len(data) == 0 || !strings.HasPrefix(string(data), "#!") {
		return errors.New("downloaded setup script is empty or invalid")
	}

	dir := filepath.Dir(destPath)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return err
	}
	tmp, err := os.CreateTemp(dir, ".blorple-setup-*.tmp")
	if err != nil {
		return err
	}
	tmpPath := tmp.Name()
	cleanup := true
	defer func() {
		if cleanup {
			_ = os.Remove(tmpPath)
		}
	}()
	if _, err := tmp.Write(data); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Sync(); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	if err := os.Chmod(tmpPath, 0o700); err != nil && runtime.GOOS != "windows" {
		return err
	}
	if err := os.Rename(tmpPath, destPath); err != nil {
		return err
	}
	cleanup = false
	return nil
}

func (a *cliApp) cmdUpdate(args []string) int {
	fs := flag.NewFlagSet("update", flag.ContinueOnError)
	fs.SetOutput(a.stderr)
	var plainFlag bool
	fs.BoolVar(&plainFlag, "plain", false, "Plain text output without color or animation")
	if err := fs.Parse(args); err != nil {
		return 2
	}
	r := a.uiRenderer(plainFlag)
	rErr := a.uiStderrRenderer(plainFlag)

	setupPath := filepath.Join(a.homeDir, "blorple-setup.sh")
	sp := r.StartSpinner("Downloading setup script")
	err := a.downloadSetupScript(setupPath)
	sp.Stop()
	if err != nil {
		fmt.Fprintln(a.stderr, rErr.ErrorLine(fmt.Sprintf("Update failed: could not download setup script (%v). Local copy was not run.", err)))
		return 1
	}
	bashBin := "bash"
	if a.lookPath != nil {
		if p, err := a.lookPath("bash"); err == nil {
			bashBin = p
		}
	}
	runArgs := []string{setupPath, "--update"}
	if plainFlag || a.forcePlain {
		runArgs = append(runArgs, "--plain")
	}
	if err := a.runInteractive(bashBin, runArgs...); err != nil {
		fmt.Fprintln(a.stderr, rErr.ErrorLine(fmt.Sprintf("Update failed: %v", err)))
		return 1
	}
	return 0
}

func (a *cliApp) cmdAgents(args []string) int {
	setupPath := filepath.Join(a.homeDir, "blorple-setup.sh")
	if _, err := os.Stat(setupPath); err != nil {
		if dlErr := a.downloadSetupScript(setupPath); dlErr != nil {
			fmt.Fprintf(a.stderr, "Cannot find ~/blorple-setup.sh and download failed: %v\n", dlErr)
			return 1
		}
	}
	bashBin := "bash"
	if a.lookPath != nil {
		if p, err := a.lookPath("bash"); err == nil {
			bashBin = p
		}
	}
	runArgs := append([]string{setupPath, "--agents-only"}, args...)
	if err := a.runInteractive(bashBin, runArgs...); err != nil {
		fmt.Fprintf(a.stderr, "Agent setup failed: %v\n", err)
		return 1
	}
	return 0
}

// dirContains reports whether target is dir itself or lies inside it.
func dirContains(dir, target string) bool {
	if dir == "" || target == "" {
		return false
	}
	absDir, errDir := filepath.Abs(dir)
	absTarget, errTarget := filepath.Abs(target)
	if errDir != nil || errTarget != nil {
		return true
	}
	rel, err := filepath.Rel(absDir, absTarget)
	if err != nil {
		return false // different volume
	}
	return rel != ".." && !strings.HasPrefix(rel, ".."+string(filepath.Separator))
}

func (a *cliApp) cmdUninstall(args []string) int {
	fs := flag.NewFlagSet("uninstall", flag.ContinueOnError)
	fs.SetOutput(a.stderr)
	var (
		yes           bool
		configDirFlag string
	)
	fs.BoolVar(&yes, "yes", false, "Skip confirmation")
	fs.BoolVar(&yes, "y", false, "Skip confirmation")
	fs.StringVar(&configDirFlag, "config-dir", "", "Config directory override")
	if err := fs.Parse(args); err != nil {
		return 2
	}

	cfgDir := a.resolveConfigDir(configDirFlag)
	cfg := loadBridgeConfig(cfgDir, a.homeDir)

	if !yes {
		question := fmt.Sprintf("Remove blorple-bridge, config (%s), and boot script? Your workspace (%s) will be kept.", cfgDir, cfg.Workspace)
		if !a.confirmPrompt(question) {
			fmt.Fprintln(a.stdout, "Cancelled.")
			return 0
		}
	}

	var stopArgs []string
	if configDirFlag != "" {
		stopArgs = []string{"--config-dir", configDirFlag}
	}
	_ = a.cmdStop(stopArgs)

	bootScript := filepath.Join(a.homeDir, ".termux", "boot", "blorple-bridge")
	_ = os.Remove(bootScript)

	if cfgDir != "" {
		// A mistaken --config-dir must not take the home folder or workspace with it.
		if dirContains(cfgDir, a.homeDir) || dirContains(cfgDir, cfg.Workspace) {
			fmt.Fprintf(a.stderr, "Kept %s: it holds your home or workspace folder. Delete the bridge files there yourself.\n", cfgDir)
		} else if err := os.RemoveAll(cfgDir); err != nil {
			fmt.Fprintf(a.stderr, "Warning: could not remove config dir %s: %v\n", cfgDir, err)
		}
	}

	if a.installDir != "" {
		_ = os.Remove(filepath.Join(a.installDir, "blorple"))
		_ = os.Remove(filepath.Join(a.installDir, "blorple-bridge"))
	}

	fmt.Fprintf(a.stdout, "Blorple bridge removed. Your workspace was kept at %s.\n", cfg.Workspace)
	return 0
}

func (a *cliApp) cmdDoctor(args []string) int {
	fs := flag.NewFlagSet("doctor", flag.ContinueOnError)
	fs.SetOutput(a.stderr)
	var (
		configDirFlag string
		plainFlag     bool
	)
	fs.StringVar(&configDirFlag, "config-dir", "", "Config directory override")
	fs.BoolVar(&plainFlag, "plain", false, "Plain text output without color")
	if err := fs.Parse(args); err != nil {
		return 2
	}
	r := a.uiRenderer(plainFlag)

	cfgDir := a.resolveConfigDir(configDirFlag)
	cfg := loadBridgeConfig(cfgDir, a.homeDir)
	tokPath := defaultTokenFile(cfgDir)
	problems := 0
	var items []ui.DoctorItem

	ok := func(label, detail string) {
		items = append(items, ui.DoctorItem{Kind: ui.DoctorOK, Label: label, Detail: detail})
	}
	warn := func(label, detail, fix string) {
		items = append(items, ui.DoctorItem{Kind: ui.DoctorWarn, Label: label, Detail: detail, Fix: fix})
	}
	fail := func(label, detail, fix string) {
		problems++
		items = append(items, ui.DoctorItem{Kind: ui.DoctorFail, Label: label, Detail: detail, Fix: fix})
	}

	// 1. Proot check
	if a.isProot != nil && a.isProot() {
		fail("Environment", "Running inside proot", ErrRunningInsideProot.Error())
	} else {
		ok("Environment", cfg.Backend)
	}

	// 2. PATH check
	pathEnv := os.Getenv("PATH")
	inPath := false
	for _, entry := range filepath.SplitList(pathEnv) {
		if filepath.Clean(entry) == filepath.Clean(a.installDir) {
			inPath = true
			break
		}
	}
	if !inPath && a.lookPath != nil {
		if _, err := a.lookPath("blorple"); err == nil {
			inPath = true
		}
	}
	if inPath {
		ok("PATH", a.installDir+" is on PATH")
	} else {
		warn("PATH", a.installDir+" is not on PATH", `Add export PATH="$HOME/.local/bin:$PATH" to ~/.bashrc`)
	}

	// 3. Version check
	if a.checkRemoteVer != nil {
		if latest, err := a.checkRemoteVer(); err == nil && latest != "" && compareSemver(latest, bridgeVersion) > 0 {
			warn("Version", fmt.Sprintf("%s (latest: %s)", bridgeVersion, latest), "Run: blorple update")
		} else {
			ok("Version", bridgeVersion)
		}
	} else {
		ok("Version", bridgeVersion)
	}

	// 4. Token file & permissions
	tok, tokErr := readExistingToken(tokPath)
	if tokErr != nil {
		if errors.Is(tokErr, os.ErrNotExist) {
			warn("Access key", "Missing ("+tokPath+")", "Run: blorple start")
		} else if errors.Is(tokErr, ErrInsecureTokenFile) {
			fail("Access key", tokErr.Error(), "chmod 600 "+tokPath)
		} else {
			fail("Access key", tokErr.Error(), "Check "+tokPath)
		}
	} else if tok == "" {
		warn("Access key", "Empty token file", "Run: blorple start")
	} else {
		ok("Access key", maskToken(tok)+" (mode 0600)")
	}

	// 5. Port / health
	if snap, hErr := a.probeHealth(cfg.Port, tok); hErr == nil && snap.OK {
		ok("Bridge port", fmt.Sprintf("Healthy on 127.0.0.1:%d (PID %d)", cfg.Port, snap.PID))
	} else {
		ln, lErr := net.Listen("tcp4", fmt.Sprintf("127.0.0.1:%d", cfg.Port))
		if lErr != nil {
			fail("Bridge port", fmt.Sprintf("127.0.0.1:%d is held by another program", cfg.Port), fmt.Sprintf("Stop the other program or run: blorple start --port %d", cfg.Port+1))
		} else {
			_ = ln.Close()
			warn("Bridge port", fmt.Sprintf("Not running on 127.0.0.1:%d", cfg.Port), "Run: blorple start")
		}
	}

	// 6. Termux tools + Termux:Boot
	if cfg.Backend == "termux" {
		if a.lookPath != nil {
			if _, err := a.lookPath("termux-wake-lock"); err == nil {
				ok("Wake lock", "termux-wake-lock found")
			} else {
				warn("Wake lock", "termux-wake-lock missing", "Install Termux:API or pkg install termux-api")
			}
		}
		bootScript := filepath.Join(a.homeDir, ".termux", "boot", "blorple-bridge")
		if _, err := os.Stat(bootScript); err == nil {
			ok("Autostart", "Boot script present (requires Termux:Boot app)")
		} else {
			warn("Autostart", "Off", "Run: blorple autostart on (needs Termux:Boot app)")
		}
	}

	// 7. Proot container & 8. Installed agents
	am := NewAgentManager(cfg.Workspace, cfgDir, cfg.Backend, false, 1)
	if cfg.Backend == "termux" {
		if a.lookPath != nil {
			if _, err := a.lookPath("proot-distro"); err == nil {
				if distro, rootfs := am.detectProotDistro(); rootfs != "" {
					ok("Proot container", fmt.Sprintf("%s (%s)", distro, rootfs))
				} else {
					warn("Proot container", "proot-distro found, Debian container not installed", "Run: proot-distro install debian")
				}
			} else {
				warn("Proot container", "proot-distro not installed (needed for OpenCode, Codex, Claude)", "Run: pkg install proot-distro")
			}
		}
	}

	agents := am.ListAgents()
	installedNames := make([]string, 0, len(agents))
	for _, ag := range agents {
		if ag.Installed {
			installedNames = append(installedNames, fmt.Sprintf("%s (%s)", ag.Name, ag.State))
		}
	}
	if len(installedNames) > 0 {
		ok("Coding agents", strings.Join(installedNames, ", "))
	} else {
		warn("Coding agents", "None installed", "Run: blorple agents")
	}

	// 9. Free disk space
	diskTarget := cfg.Workspace
	if _, err := os.Stat(diskTarget); err != nil {
		diskTarget = a.homeDir
	}
	if a.freeDisk != nil && diskTarget != "" {
		if freeBytes, err := a.freeDisk(diskTarget); err == nil {
			freeMB := freeBytes / (1024 * 1024)
			if freeMB < 500 {
				warn("Disk space", fmt.Sprintf("%d MB free", freeMB), "Free up storage space")
			} else {
				ok("Disk space", fmt.Sprintf("%.1f GB free", float64(freeBytes)/(1024*1024*1024)))
			}
		}
	}

	// 10. Battery & Android 12+ phantom process killer
	if cfg.Backend == "termux" {
		warn("Battery", "Set Termux to Unrestricted battery in Android settings", "Android Settings > Apps > Termux > Battery > Unrestricted")
	}
	if a.procCount != nil {
		pcount := a.procCount()
		if pcount >= phantomProcessWarnThreshold {
			warn(
				"Process count",
				fmt.Sprintf("%d/%d Termux processes (near Android 12+ phantom process limit)", pcount, phantomProcessLimit),
				"Android 14+: Settings > Developer Options > Disable child process restrictions; Android 12/13: adb shell settings put global settings_enable_monitor_phantom_procs false",
			)
		} else if pcount > 0 {
			ok("Process count", fmt.Sprintf("%d/%d Termux processes", pcount, phantomProcessLimit))
		} else if cfg.Backend == "termux" {
			warn(
				"Phantom procs",
				"Android 12+ kills >32 background processes",
				"Android 14+: Disable child process restrictions; Android 12/13: adb shell settings put global settings_enable_monitor_phantom_procs false",
			)
		}
	}

	fmt.Fprint(a.stdout, r.FormatDoctor(bridgeVersion, cfg.Backend, items, problems))
	if problems > 0 {
		return 1
	}
	return 0
}
