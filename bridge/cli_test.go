package main

import (
	"bytes"
	"fmt"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"sync"
	"testing"
	"time"
)

// TestFakeBridgeHelper acts as a detached fake blorple-bridge binary when
// invoked with BLORPLE_TEST_FAKE_BRIDGE=1 by CLI lifecycle tests.
func TestFakeBridgeHelper(t *testing.T) {
	if os.Getenv("BLORPLE_TEST_FAKE_BRIDGE") != "1" {
		return
	}
	// Strip everything up to "--" so the remaining args are ["serve", ...].
	args := os.Args[1:]
	idx := -1
	for i, a := range args {
		if a == "--" {
			idx = i
			break
		}
	}
	if idx < 0 || idx+1 >= len(args) {
		os.Exit(2)
	}
	subArgs := args[idx+1:]
	app := newDefaultCLIApp()
	app.isProot = func() bool { return false }
	app.acquireWakeLock = func(string) bool { return false }
	app.releaseWakeLock = func(string) bool { return false }
	code := app.Run(subArgs)
	os.Exit(code)
}

func freeLoopbackPort(t *testing.T) int {
	t.Helper()
	ln, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		t.Fatalf("failed to allocate free loopback port: %v", err)
	}
	port := ln.Addr().(*net.TCPAddr).Port
	_ = ln.Close()
	return port
}

func newTestCLIApp(t *testing.T) (*cliApp, *bytes.Buffer, *bytes.Buffer) {
	t.Helper()
	root := t.TempDir()
	cfgDir := filepath.Join(root, "config")
	homeDir := filepath.Join(root, "home")
	installDir := filepath.Join(homeDir, ".local", "bin")
	_ = os.MkdirAll(cfgDir, 0o700)
	_ = os.MkdirAll(installDir, 0o755)

	var stdout, stderr bytes.Buffer
	app := newDefaultCLIApp()
	app.stdout = &stdout
	app.stderr = &stderr
	app.stdin = strings.NewReader("")
	app.configDir = cfgDir
	app.homeDir = homeDir
	app.installDir = installDir
	app.skipUpdateCheck = true
	app.checkRemoteVer = func() (string, error) { return "", nil }
	app.isProot = func() bool { return false }
	app.acquireWakeLock = func(string) bool { return false }
	app.releaseWakeLock = func(string) bool { return false }
	app.openURL = func(string) error { return nil }
	app.serveCommandPath = os.Args[0]
	app.extraServeArgs = []string{"-test.run=^TestFakeBridgeHelper$", "--"}
	app.serveEnv = []string{"BLORPLE_TEST_FAKE_BRIDGE=1"}
	// In tests our fake binary is the test binary itself, whose /proc/<pid>/cmdline
	// does not contain "blorple-bridge". Tests for reused PID override this explicitly.
	app.isBridgePID = func(pid int) bool { return osProcessAlive(pid) }
	app.terminatePID = func(pid int) error {
		p, err := os.FindProcess(pid)
		if err != nil {
			return err
		}
		if runtime.GOOS == "windows" {
			return p.Kill()
		}
		return p.Signal(os.Interrupt)
	}
	app.forceKillPID = func(pid int) error {
		p, err := os.FindProcess(pid)
		if err != nil {
			return err
		}
		return p.Kill()
	}
	app.healthWaitMax = 5 * time.Second
	app.stopWaitMax = 4 * time.Second
	return app, &stdout, &stderr
}

func TestCLI_HelpDispatchAndTypo(t *testing.T) {
	app, stdout, stderr := newTestCLIApp(t)

	// No arguments, -h, --help, and help must produce identical output and exit 0.
	outputs := make([]string, 0, 4)
	for _, argv := range [][]string{{}, {"-h"}, {"--help"}, {"help"}} {
		stdout.Reset()
		stderr.Reset()
		if code := app.Run(argv); code != 0 {
			t.Fatalf("argv=%v: expected exit 0, got %d (stderr=%q)", argv, code, stderr.String())
		}
		outputs = append(outputs, stdout.String())
	}
	for i := 1; i < len(outputs); i++ {
		if outputs[i] != outputs[0] {
			t.Fatalf("help output mismatch between index 0 and %d:\n---0---\n%s\n---%d---\n%s", i, outputs[0], i, outputs[i])
		}
	}

	helpText := outputs[0]
	// Version must come from bridgeVersion constant.
	wantHeader := fmt.Sprintf("Blorple bridge %s: connects the Blorple app to Termux.", bridgeVersion)
	if !strings.HasPrefix(helpText, wantHeader) {
		t.Fatalf("expected help header %q, got %q", wantHeader, helpText)
	}

	// Every user-facing subcommand must appear in the help text.
	for _, cmd := range userFacingCommands {
		if !strings.Contains(helpText, cmd) {
			t.Fatalf("expected subcommand %q to appear in help text", cmd)
		}
	}

	// <command> -h and help <command> must work for every command.
	for _, cmd := range allCommands {
		stdout.Reset()
		stderr.Reset()
		if code := app.Run([]string{cmd, "-h"}); code != 0 {
			t.Fatalf("%s -h: expected exit 0, got %d (stderr=%q)", cmd, code, stderr.String())
		}
		if strings.TrimSpace(stdout.String()) == "" {
			t.Fatalf("%s -h: expected non-empty help output", cmd)
		}

		stdout.Reset()
		stderr.Reset()
		if code := app.Run([]string{"help", cmd}); code != 0 {
			t.Fatalf("help %s: expected exit 0, got %d (stderr=%q)", cmd, code, stderr.String())
		}
		if strings.TrimSpace(stdout.String()) == "" {
			t.Fatalf("help %s: expected non-empty help output", cmd)
		}
	}

	// Typo suggestion + exit code 2.
	typos := map[string]string{
		"strat":    "start",
		"stauts":   "status",
		"doctro":   "doctor",
		"unistall": "uninstall",
	}
	for bad, want := range typos {
		stdout.Reset()
		stderr.Reset()
		if code := app.Run([]string{bad}); code != 2 {
			t.Fatalf("typo %q: expected exit 2, got %d", bad, code)
		}
		wantMsg := fmt.Sprintf("Unknown command %q. Did you mean %q?", bad, want)
		if !strings.Contains(stderr.String(), wantMsg) {
			t.Fatalf("typo %q: expected %q in stderr, got %q", bad, wantMsg, stderr.String())
		}
	}

	// Distant unknown command still exits 2 and prints help.
	stdout.Reset()
	stderr.Reset()
	if code := app.Run([]string{"zzzzzzzz"}); code != 2 {
		t.Fatalf("unknown command: expected exit 2, got %d", code)
	}
	if !strings.Contains(stderr.String(), `Unknown command "zzzzzzzz".`) {
		t.Fatalf("unexpected stderr for unknown command: %q", stderr.String())
	}

	// Flag-first backward compatibility (--version still works, and flags dispatch to serve).
	stdout.Reset()
	stderr.Reset()
	if code := app.Run([]string{"--version"}); code != 0 {
		t.Fatalf("--version: expected exit 0, got %d", code)
	}
	if !strings.Contains(stdout.String(), "blorple-bridge "+bridgeVersion) {
		t.Fatalf("--version: unexpected output %q", stdout.String())
	}

	// Flag-first --port dispatches to serve (verified via proot guard).
	app.isProot = func() bool { return true }
	stdout.Reset()
	stderr.Reset()
	if code := app.Run([]string{"--port", "8765"}); code != 1 {
		t.Fatalf("flag-first serve in proot: expected exit 1, got %d", code)
	}
	if !strings.Contains(stderr.String(), ErrRunningInsideProot.Error()) {
		t.Fatalf("flag-first serve in proot: expected proot error, got %q", stderr.String())
	}
}

func TestCLI_StartStopStatus_FakeBinary(t *testing.T) {
	app, stdout, stderr := newTestCLIApp(t)
	port := freeLoopbackPort(t)
	portArg := fmt.Sprintf("%d", port)
	ws := filepath.Join(app.homeDir, "blorple_workspace")

	t.Cleanup(func() {
		app.Run([]string{"stop"})
	})

	// 1. Status while stopped exits 1.
	if code := app.Run([]string{"status"}); code != 1 {
		t.Fatalf("status while stopped: expected exit 1, got %d (out=%q err=%q)", code, stdout.String(), stderr.String())
	}
	if !strings.Contains(stdout.String(), "stopped") {
		t.Fatalf("expected stopped status, got %q", stdout.String())
	}

	// 2. Start bridge.
	stdout.Reset()
	stderr.Reset()
	if code := app.Run([]string{"start", "--port", portArg, "--workspace", ws}); code != 0 {
		t.Fatalf("start failed: code=%d out=%q err=%q", code, stdout.String(), stderr.String())
	}
	if !strings.Contains(stdout.String(), fmt.Sprintf("Running on 127.0.0.1:%d", port)) {
		t.Fatalf("expected Running message, got %q", stdout.String())
	}

	// Read created token and verify it was NOT printed.
	tok, err := readExistingToken(defaultTokenFile(app.configDir))
	if err != nil || !strings.HasPrefix(tok, "blrp_") {
		t.Fatalf("expected token file created on start, err=%v", err)
	}
	if strings.Contains(stdout.String(), tok) || strings.Contains(stderr.String(), tok) {
		t.Fatalf("token leaked during start")
	}

	// 3. Second start says already running.
	stdout.Reset()
	stderr.Reset()
	if code := app.Run([]string{"start", "--port", portArg}); code != 0 {
		t.Fatalf("second start failed: code=%d out=%q err=%q", code, stdout.String(), stderr.String())
	}
	if !strings.Contains(stdout.String(), "Already running on 127.0.0.1:"+portArg) {
		t.Fatalf("expected Already running message, got %q", stdout.String())
	}

	// 4. Status while running exits 0 and NEVER shows token.
	stdout.Reset()
	stderr.Reset()
	if code := app.Run([]string{"status"}); code != 0 {
		t.Fatalf("status while running failed: code=%d out=%q err=%q", code, stdout.String(), stderr.String())
	}
	statusOut := stdout.String()
	for _, want := range []string{"Status:   running", "Port:     127.0.0.1:" + portArg, "Version:  " + bridgeVersion, "Health:   ok"} {
		if !strings.Contains(statusOut, want) {
			t.Fatalf("status output missing %q:\n%s", want, statusOut)
		}
	}
	if strings.Contains(statusOut, tok) || strings.Contains(statusOut, strings.TrimPrefix(tok, "blrp_")) {
		t.Fatalf("token leaked into status output: %q", statusOut)
	}

	// Status --json also never includes token.
	stdout.Reset()
	if code := app.Run([]string{"status", "--json"}); code != 0 {
		t.Fatalf("status --json failed: code=%d", code)
	}
	if strings.Contains(stdout.String(), tok) {
		t.Fatalf("token leaked into status --json")
	}

	// 5. Stop bridge cleanly.
	stdout.Reset()
	stderr.Reset()
	if code := app.Run([]string{"stop"}); code != 0 {
		t.Fatalf("stop failed: code=%d out=%q err=%q", code, stdout.String(), stderr.String())
	}
	if !strings.Contains(stdout.String(), "Bridge stopped.") {
		t.Fatalf("expected Bridge stopped message, got %q", stdout.String())
	}

	// 6. Status is stopped again.
	stdout.Reset()
	if code := app.Run([]string{"status"}); code != 1 {
		t.Fatalf("status after stop: expected exit 1, got %d (out=%q)", code, stdout.String())
	}
}

func TestCLI_StaleAndReusedPID(t *testing.T) {
	app, stdout, stderr := newTestCLIApp(t)
	port := freeLoopbackPort(t)
	portArg := fmt.Sprintf("%d", port)
	pidPath := defaultPIDFile(app.configDir)

	// 1. Stale dead PID: stop cleans it up without error.
	if err := writePIDFile(pidPath, 999999); err != nil {
		t.Fatal(err)
	}
	app.processAlive = func(pid int) bool { return false }
	if code := app.Run([]string{"stop"}); code != 0 {
		t.Fatalf("stop with stale PID failed: code=%d err=%q", code, stderr.String())
	}
	if _, err := os.Stat(pidPath); !os.IsNotExist(err) {
		t.Fatalf("expected stale PID file to be removed")
	}

	// 2. Reused PID: PID is alive, but belongs to another program (isBridgePID == false).
	// Stop MUST NOT signal it and must remove the stale PID file.
	if err := writePIDFile(pidPath, 424242); err != nil {
		t.Fatal(err)
	}
	signalled := false
	app.processAlive = func(pid int) bool { return pid == 424242 }
	app.isBridgePID = func(pid int) bool { return false }
	app.terminatePID = func(pid int) error {
		signalled = true
		return nil
	}
	stdout.Reset()
	stderr.Reset()
	if code := app.Run([]string{"stop"}); code != 0 {
		t.Fatalf("stop with reused PID failed: code=%d err=%q", code, stderr.String())
	}
	if signalled {
		t.Fatalf("must NEVER signal a reused PID belonging to another process")
	}
	if _, err := os.Stat(pidPath); !os.IsNotExist(err) {
		t.Fatalf("expected reused PID file to be removed")
	}

	// 3. Start also ignores and cleans up a reused PID file, then starts cleanly.
	if err := writePIDFile(pidPath, 424242); err != nil {
		t.Fatal(err)
	}
	app.processAlive = osProcessAlive
	app.isBridgePID = func(pid int) bool { return pid != 424242 && osProcessAlive(pid) }
	app.terminatePID = func(pid int) error {
		p, err := os.FindProcess(pid)
		if err != nil {
			return err
		}
		if runtime.GOOS == "windows" {
			return p.Kill()
		}
		return p.Signal(os.Interrupt)
	}
	t.Cleanup(func() { app.Run([]string{"stop"}) })

	stdout.Reset()
	stderr.Reset()
	if code := app.Run([]string{"start", "--port", portArg}); code != 0 {
		t.Fatalf("start after reused PID failed: code=%d out=%q err=%q", code, stdout.String(), stderr.String())
	}
	if !strings.Contains(stdout.String(), "Running on 127.0.0.1:"+portArg) {
		t.Fatalf("expected bridge to start cleanly, got %q", stdout.String())
	}
}

func TestCLI_Start_PortTaken(t *testing.T) {
	app, stdout, stderr := newTestCLIApp(t)
	ln, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer ln.Close()
	takenPort := ln.Addr().(*net.TCPAddr).Port

	code := app.Run([]string{"start", "--port", fmt.Sprintf("%d", takenPort)})
	if code == 0 {
		t.Fatalf("expected start to fail when port %d is held by another program (out=%q)", takenPort, stdout.String())
	}
	if !strings.Contains(stderr.String(), "already in use") {
		t.Fatalf("expected clear port-in-use message, got %q", stderr.String())
	}
}

func TestCLI_Start_TwoStartsAtOnce(t *testing.T) {
	base, _, _ := newTestCLIApp(t)
	port := freeLoopbackPort(t)
	portArg := fmt.Sprintf("%d", port)
	ws := filepath.Join(base.homeDir, "blorple_workspace")

	makeRunner := func() (*cliApp, *bytes.Buffer, *bytes.Buffer) {
		var out, errBuf bytes.Buffer
		cp := *base
		cp.stdout = &out
		cp.stderr = &errBuf
		return &cp, &out, &errBuf
	}

	app1, out1, err1 := makeRunner()
	app2, out2, err2 := makeRunner()

	t.Cleanup(func() {
		cleaner, _, _ := makeRunner()
		cleaner.Run([]string{"stop"})
	})

	var wg sync.WaitGroup
	var code1, code2 int
	wg.Add(2)
	go func() {
		defer wg.Done()
		code1 = app1.Run([]string{"start", "--port", portArg, "--workspace", ws})
	}()
	go func() {
		defer wg.Done()
		code2 = app2.Run([]string{"start", "--port", portArg, "--workspace", ws})
	}()
	wg.Wait()

	if code1 != 0 || code2 != 0 {
		t.Fatalf("expected both concurrent starts to exit 0: code1=%d (out=%q err=%q), code2=%d (out=%q err=%q)",
			code1, out1.String(), err1.String(), code2, out2.String(), err2.String())
	}

	combined := out1.String() + "\n" + out2.String()
	if !strings.Contains(combined, "Running on 127.0.0.1:"+portArg) {
		t.Fatalf("expected one caller to start the bridge, combined output:\n%s", combined)
	}
	if !strings.Contains(combined, "Already running on 127.0.0.1:"+portArg) {
		t.Fatalf("expected the second caller to see bridge already running, combined output:\n%s", combined)
	}
}

func TestCLI_Pair_MasksByDefaultAndShowsWithFlag(t *testing.T) {
	app, stdout, stderr := newTestCLIApp(t)
	secret := "blrp_0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
	if err := writeTokenFileAtomic(defaultTokenFile(app.configDir), secret); err != nil {
		t.Fatal(err)
	}
	_ = saveBridgeConfig(app.configDir, BridgeConfig{
		Port:      8765,
		Workspace: filepath.Join(app.homeDir, "blorple_workspace"),
		Backend:   "termux",
		Version:   bridgeVersion,
	})

	openedURI := ""
	app.openURL = func(uri string) error {
		openedURI = uri
		return nil
	}

	// Default pair: opens URI via termux-open-url, prints masked key only.
	if code := app.Run([]string{"pair"}); code != 0 {
		t.Fatalf("pair failed: code=%d err=%q", code, stderr.String())
	}
	if !strings.Contains(openedURI, secret) {
		t.Fatalf("expected termux-open-url to receive full pairing URI")
	}
	if strings.Contains(stdout.String(), secret) || strings.Contains(stdout.String(), strings.TrimPrefix(secret, "blrp_")) {
		t.Fatalf("default pair leaked full token: %q", stdout.String())
	}
	if !strings.Contains(stdout.String(), maskToken(secret)) {
		t.Fatalf("expected masked token %q in pair output: %q", maskToken(secret), stdout.String())
	}

	// pair --show-key: prints full token and URI.
	stdout.Reset()
	if code := app.Run([]string{"pair", "--show-key", "--no-open"}); code != 0 {
		t.Fatalf("pair --show-key failed: code=%d", code)
	}
	if !strings.Contains(stdout.String(), secret) || !strings.Contains(stdout.String(), "blorple://pair?") {
		t.Fatalf("expected full key and URI with --show-key, got %q", stdout.String())
	}
}

func TestCLI_TokenRotate_AsksBeforeActing(t *testing.T) {
	app, stdout, stderr := newTestCLIApp(t)
	tokPath := defaultTokenFile(app.configDir)
	origSecret := "blrp_aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
	if err := writeTokenFileAtomic(tokPath, origSecret); err != nil {
		t.Fatal(err)
	}

	// Declining confirmation leaves token unchanged.
	app.stdin = strings.NewReader("n\n")
	if code := app.Run([]string{"token", "rotate"}); code != 0 {
		t.Fatalf("token rotate decline failed: code=%d err=%q", code, stderr.String())
	}
	afterDecline, _ := readExistingToken(tokPath)
	if afterDecline != origSecret {
		t.Fatalf("token should not change when user answers no")
	}

	// Confirming rotates token atomically and does not leak raw new token.
	stdout.Reset()
	app.stdin = strings.NewReader("y\n")
	if code := app.Run([]string{"token", "rotate"}); code != 0 {
		t.Fatalf("token rotate confirm failed: code=%d out=%q err=%q", code, stdout.String(), stderr.String())
	}
	afterRotate, err := readExistingToken(tokPath)
	if err != nil {
		t.Fatal(err)
	}
	if afterRotate == origSecret || !strings.HasPrefix(afterRotate, "blrp_") {
		t.Fatalf("expected rotated token, got %q", afterRotate)
	}
	if strings.Contains(stdout.String(), afterRotate) {
		t.Fatalf("token rotate leaked full new token to stdout")
	}
}

func TestCLI_Uninstall_AsksAndKeepsWorkspace(t *testing.T) {
	app, stdout, stderr := newTestCLIApp(t)
	ws := filepath.Join(app.homeDir, "blorple_workspace")
	if err := os.MkdirAll(ws, 0o755); err != nil {
		t.Fatal(err)
	}
	keepFile := filepath.Join(ws, "my-project.txt")
	if err := os.WriteFile(keepFile, []byte("precious code\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	if err := writeTokenFileAtomic(defaultTokenFile(app.configDir), "blrp_bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"); err != nil {
		t.Fatal(err)
	}
	binFile := filepath.Join(app.installDir, "blorple-bridge")
	linkFile := filepath.Join(app.installDir, "blorple")
	_ = os.WriteFile(binFile, []byte("bin"), 0o755)
	_ = os.WriteFile(linkFile, []byte("link"), 0o755)
	bootDir := filepath.Join(app.homeDir, ".termux", "boot")
	_ = os.MkdirAll(bootDir, 0o700)
	bootFile := filepath.Join(bootDir, "blorple-bridge")
	_ = os.WriteFile(bootFile, []byte("#!/bin/sh\n"), 0o700)

	// Declining keeps everything.
	app.stdin = strings.NewReader("no\n")
	if code := app.Run([]string{"uninstall"}); code != 0 {
		t.Fatalf("uninstall decline failed: code=%d err=%q", code, stderr.String())
	}
	if _, err := os.Stat(binFile); err != nil {
		t.Fatalf("expected binary to remain after declining uninstall")
	}

	// Confirming removes binary, symlink, config, boot script, but KEEPS workspace!
	stdout.Reset()
	app.stdin = strings.NewReader("yes\n")
	if code := app.Run([]string{"uninstall"}); code != 0 {
		t.Fatalf("uninstall confirm failed: code=%d out=%q err=%q", code, stdout.String(), stderr.String())
	}
	for _, removed := range []string{binFile, linkFile, bootFile, app.configDir} {
		if _, err := os.Stat(removed); !os.IsNotExist(err) {
			t.Fatalf("expected %s to be removed on uninstall", removed)
		}
	}
	data, err := os.ReadFile(keepFile)
	if err != nil || string(data) != "precious code\n" {
		t.Fatalf("uninstall MUST keep ~/blorple_workspace intact; err=%v data=%q", err, string(data))
	}
}

func TestCLI_AutostartLogsUpdateDoctorVersion(t *testing.T) {
	app, stdout, stderr := newTestCLIApp(t)

	// Autostart on / off
	if code := app.Run([]string{"autostart", "on"}); code != 0 {
		t.Fatalf("autostart on failed: code=%d err=%q", code, stderr.String())
	}
	bootScript := filepath.Join(app.homeDir, ".termux", "boot", "blorple-bridge")
	rawBoot, err := os.ReadFile(bootScript)
	if err != nil || !strings.Contains(string(rawBoot), "blorple") {
		t.Fatalf("expected boot script with blorple start, err=%v content=%q", err, string(rawBoot))
	}
	if code := app.Run([]string{"autostart", "off"}); code != 0 {
		t.Fatalf("autostart off failed: code=%d", code)
	}
	if _, err := os.Stat(bootScript); !os.IsNotExist(err) {
		t.Fatalf("expected boot script removed after autostart off")
	}

	// Logs tail & rotation
	logPath := defaultLogFile(app.configDir)
	rw, err := newRotatingLogWriter(logPath, 64)
	if err != nil {
		t.Fatal(err)
	}
	_, _ = rw.Write([]byte("line-1-old-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n"))
	_, _ = rw.Write([]byte("line-2-new\nline-3-latest\n"))
	_ = rw.Close()
	if _, err := os.Stat(logPath + ".1"); err != nil {
		t.Fatalf("expected rotated .1 log backup: %v", err)
	}

	stdout.Reset()
	if code := app.Run([]string{"logs", "-n", "1"}); code != 0 {
		t.Fatalf("logs -n 1 failed: code=%d err=%q", code, stderr.String())
	}
	if strings.TrimSpace(stdout.String()) != "line-3-latest" {
		t.Fatalf("expected last line 'line-3-latest', got %q", stdout.String())
	}

	// Update: download failure must NEVER run the old local copy.
	oldSetup := filepath.Join(app.homeDir, "blorple-setup.sh")
	_ = os.WriteFile(oldSetup, []byte("#!/usr/bin/env bash\necho old\n"), 0o700)
	ranOld := false
	app.runInteractive = func(name string, args ...string) error {
		ranOld = true
		return nil
	}
	failSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusInternalServerError)
	}))
	defer failSrv.Close()
	app.setupURL = failSrv.URL
	app.httpClient = failSrv.Client()

	if code := app.Run([]string{"update"}); code == 0 {
		t.Fatalf("expected update to fail when download fails")
	}
	if ranOld {
		t.Fatalf("update must NEVER run old local setup.sh when download fails")
	}

	// Update: success downloads fresh script and invokes bash <path> --update.
	okSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = w.Write([]byte("#!/usr/bin/env bash\nBRIDGE_VERSION=\"9.9.9\"\n"))
	}))
	defer okSrv.Close()
	app.setupURL = okSrv.URL
	app.httpClient = okSrv.Client()
	var ranCmd string
	var ranArgs []string
	app.runInteractive = func(name string, args ...string) error {
		ranCmd = name
		ranArgs = args
		return nil
	}
	if code := app.Run([]string{"update"}); code != 0 {
		t.Fatalf("update failed on 200 OK: code=%d err=%q", code, stderr.String())
	}
	if ranCmd == "" || len(ranArgs) < 2 || ranArgs[1] != "--update" {
		t.Fatalf("expected bash ~/blorple-setup.sh --update, got %q %v", ranCmd, ranArgs)
	}

	// Version update hint (with mock server returning 9.9.9).
	app.skipUpdateCheck = false
	app.checkRemoteVer = app.fetchLatestBridgeVersion
	stdout.Reset()
	if code := app.Run([]string{"version"}); code != 0 {
		t.Fatalf("version failed: code=%d", code)
	}
	if !strings.Contains(stdout.String(), "Update available: 9.9.9") {
		t.Fatalf("expected update hint in version output, got %q", stdout.String())
	}

	// Doctor checks phantom process warning and masks token.
	secret := "blrp_cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc"
	_ = writeTokenFileAtomic(defaultTokenFile(app.configDir), secret)
	app.procCount = func() int { return 28 }
	stdout.Reset()
	_ = app.Run([]string{"doctor"})
	docOut := stdout.String()
	if strings.Contains(docOut, secret) {
		t.Fatalf("doctor leaked raw token")
	}
	if !strings.Contains(docOut, "settings_enable_monitor_phantom_procs") {
		t.Fatalf("expected phantom process killer adb command in doctor output:\n%s", docOut)
	}
}

func TestDirContainsGuardsUninstall(t *testing.T) {
	home := t.TempDir()
	if !dirContains(home, home) || !dirContains(home, filepath.Join(home, "blorple_workspace")) {
		t.Fatal("expected home and its workspace to be protected")
	}
	if dirContains(filepath.Join(home, ".config", "blorple-bridge"), home) {
		t.Fatal("expected the real config dir to be removable")
	}
}
