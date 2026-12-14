package main

import (
	"bytes"
	"errors"
	"log"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
)

func TestResolveBridgeToken_CreatesMissingAtomicallyAndNeverLogsToken(t *testing.T) {
	dir := t.TempDir()
	tokPath := filepath.Join(dir, "cfg", "token")

	var logBuf bytes.Buffer
	logger := log.New(&logBuf, "", 0)

	tok, created, err := resolveBridgeToken("", tokPath, true, "", logger)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if !created {
		t.Fatalf("expected created=true for missing token file")
	}
	if !strings.HasPrefix(tok, "blrp_") || len(tok) != len("blrp_")+64 {
		t.Fatalf("unexpected token format (len=%d)", len(tok))
	}

	logged := logBuf.String()
	if !strings.Contains(logged, "New access key created. Run `blorple pair`.") {
		t.Fatalf("expected creation notice in log, got %q", logged)
	}
	if strings.Contains(logged, tok) || strings.Contains(logged, strings.TrimPrefix(tok, "blrp_")) {
		t.Fatalf("token leaked into log output: %q", logged)
	}

	info, err := os.Stat(tokPath)
	if err != nil {
		t.Fatalf("expected token file on disk: %v", err)
	}
	if runtime.GOOS != "windows" && info.Mode().Perm() != 0o600 {
		t.Fatalf("expected token file mode 0600, got %04o", info.Mode().Perm())
	}

	// Second call loads the same token and logs nothing.
	logBuf.Reset()
	tok2, created2, err := resolveBridgeToken("", tokPath, true, "", logger)
	if err != nil {
		t.Fatalf("unexpected error reloading token: %v", err)
	}
	if created2 {
		t.Fatalf("expected created=false on reload")
	}
	if tok2 != tok {
		t.Fatalf("reloaded token did not match written token")
	}
	if strings.Contains(logBuf.String(), tok) {
		t.Fatalf("token leaked into log output on reload")
	}
}

func TestResolveBridgeToken_EmptyFileRecreatesAtomically(t *testing.T) {
	dir := t.TempDir()
	tokPath := filepath.Join(dir, "token")
	if err := os.WriteFile(tokPath, []byte("   \n"), 0o600); err != nil {
		t.Fatal(err)
	}

	var logBuf bytes.Buffer
	logger := log.New(&logBuf, "", 0)

	tok, created, err := resolveBridgeToken("", tokPath, true, "", logger)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if !created || !strings.HasPrefix(tok, "blrp_") {
		t.Fatalf("expected newly generated token for empty file, created=%v", created)
	}
	if strings.Contains(logBuf.String(), tok) {
		t.Fatalf("token leaked into log output")
	}
	if !strings.Contains(logBuf.String(), "New access key created. Run `blorple pair`.") {
		t.Fatalf("expected creation notice, got %q", logBuf.String())
	}
}

func TestValidateTokenFileMode_RefusesLoosePermissions(t *testing.T) {
	tokPath := "/home/user/.config/blorple-bridge/token"
	if err := validateTokenFileMode(tokPath, 0o600); err != nil {
		t.Fatalf("expected mode 0600 to pass, got %v", err)
	}

	for _, bad := range []os.FileMode{0o644, 0o640, 0o666, 0o604, 0o700, 0o400} {
		err := validateTokenFileMode(tokPath, bad)
		if !errors.Is(err, ErrInsecureTokenFile) {
			t.Fatalf("mode %04o: expected ErrInsecureTokenFile, got %v", bad, err)
		}
		if !strings.Contains(err.Error(), "chmod 600") {
			t.Fatalf("mode %04o: expected chmod 600 fix in message, got %q", bad, err.Error())
		}
	}
}

func TestResolveBridgeToken_LoosePermissionsOnUnix(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("POSIX chmod 0600 check is skipped on Windows")
	}
	dir := t.TempDir()
	tokPath := filepath.Join(dir, "token")
	secret := "blrp_0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
	if err := os.WriteFile(tokPath, []byte(secret+"\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.Chmod(tokPath, 0o644); err != nil {
		t.Fatal(err)
	}

	var logBuf bytes.Buffer
	logger := log.New(&logBuf, "", 0)

	_, _, err := resolveBridgeToken("", tokPath, true, "", logger)
	if !errors.Is(err, ErrInsecureTokenFile) {
		t.Fatalf("expected ErrInsecureTokenFile, got %v", err)
	}
	if !strings.Contains(err.Error(), "chmod 600") {
		t.Fatalf("expected chmod 600 instruction in error, got %q", err.Error())
	}
	if strings.Contains(err.Error(), secret) || strings.Contains(logBuf.String(), secret) {
		t.Fatalf("token leaked in error or log output")
	}
}

func TestResolveBridgeToken_BackwardCompatAndPrecedence(t *testing.T) {
	dir := t.TempDir()
	missingFile := filepath.Join(dir, "should-not-exist")
	var logBuf bytes.Buffer
	logger := log.New(&logBuf, "", 0)

	// 1. --token flag works and does not touch token file or log token.
	flagSecret := "blrp_flag_secret_0123456789abcdef0123456789abcdef"
	tok, created, err := resolveBridgeToken(flagSecret, missingFile, false, "blrp_env_ignored", logger)
	if err != nil || created || tok != flagSecret {
		t.Fatalf("expected --token to win: tok=%q created=%v err=%v", tok, created, err)
	}
	if _, statErr := os.Stat(missingFile); !os.IsNotExist(statErr) {
		t.Fatalf("expected missing token file not to be created when --token is passed")
	}
	if strings.Contains(logBuf.String(), flagSecret) {
		t.Fatalf("flag token leaked to logs")
	}

	// 2. BLORPLE_BRIDGE_TOKEN env works when --token-file is not explicitly set.
	envSecret := "blrp_env_secret_0123456789abcdef0123456789abcdef"
	tok, created, err = resolveBridgeToken("", missingFile, false, envSecret, logger)
	if err != nil || created || tok != envSecret {
		t.Fatalf("expected env token to be used: tok=%q created=%v err=%v", tok, created, err)
	}
	if strings.Contains(logBuf.String(), envSecret) {
		t.Fatalf("env token leaked to logs")
	}

	// 3. Explicit --token-file takes precedence over BLORPLE_BRIDGE_TOKEN.
	fileSecret := "blrp_file_secret_0123456789abcdef0123456789abcdef"
	explicitFile := filepath.Join(dir, "explicit_token")
	if err := writeTokenFileAtomic(explicitFile, fileSecret); err != nil {
		t.Fatal(err)
	}
	tok, created, err = resolveBridgeToken("", explicitFile, true, envSecret, logger)
	if err != nil || created || tok != fileSecret {
		t.Fatalf("expected explicit --token-file to take precedence: tok=%q created=%v err=%v", tok, created, err)
	}
	if strings.Contains(logBuf.String(), fileSecret) {
		t.Fatalf("file token leaked to logs")
	}
}

func TestBridgeLock_ExclusiveAndRelease(t *testing.T) {
	lockPath := filepath.Join(t.TempDir(), "bridge.lock")

	lock1, err := AcquireBridgeLock(lockPath)
	if err != nil {
		t.Fatalf("AcquireBridgeLock failed: %v", err)
	}

	held, pid, err := IsBridgeLockHeld(lockPath)
	if err != nil {
		t.Fatalf("IsBridgeLockHeld error: %v", err)
	}
	if !held || pid != os.Getpid() {
		t.Fatalf("expected lock held by pid %d, got held=%v pid=%d", os.Getpid(), held, pid)
	}

	// Second acquisition while held must fail with ErrBridgeAlreadyLocked.
	if lock2, err := AcquireBridgeLock(lockPath); err == nil {
		_ = lock2.Release()
		t.Fatalf("expected second AcquireBridgeLock to fail while lock is held")
	} else if !errors.Is(err, ErrBridgeAlreadyLocked) {
		t.Fatalf("expected ErrBridgeAlreadyLocked, got %v", err)
	}

	if err := lock1.Release(); err != nil {
		t.Fatalf("Release failed: %v", err)
	}

	held, _, err = IsBridgeLockHeld(lockPath)
	if err != nil {
		t.Fatalf("IsBridgeLockHeld after release error: %v", err)
	}
	if held {
		t.Fatalf("expected lock to be free after Release")
	}

	lock3, err := AcquireBridgeLock(lockPath)
	if err != nil {
		t.Fatalf("re-acquiring lock after release failed: %v", err)
	}
	_ = lock3.Release()
}

func TestCmdlineMatchesBridgeAndSignalGuard(t *testing.T) {
	cases := []struct {
		name string
		raw  []byte
		want bool
	}{
		{"termux full path", []byte("/data/data/com.termux/files/home/.local/bin/blorple-bridge\x00--port\x008765\x00"), true},
		{"bare blorple-bridge serve", []byte("blorple-bridge\x00serve\x00"), true},
		{"arch suffixed binary", []byte("/tmp/blorple-bridge-linux-arm64\x00--token-file\x00/tmp/tok\x00"), true},
		{"blorple symlink serve", []byte("/data/data/com.termux/files/home/.local/bin/blorple\x00serve\x00"), true},
		{"blorple symlink flag-first", []byte("/data/data/com.termux/files/home/.local/bin/blorple\x00--port\x008765\x00"), true},
		{"blorple logs subcommand", []byte("/data/data/com.termux/files/home/.local/bin/blorple\x00logs\x00-f\x00"), false},
		{"unrelated process with bridge arg", []byte("/usr/bin/vim\x00/home/u/.config/blorple-bridge/bridge.log\x00"), false},
		{"reused pid sleep", []byte("/bin/sleep\x0060\x00"), false},
		{"empty cmdline", []byte{}, false},
	}
	for _, tc := range cases {
		if got := cmdlineMatchesBridge(tc.raw); got != tc.want {
			t.Errorf("%s: cmdlineMatchesBridge(%q) = %v, want %v", tc.name, string(tc.raw), got, tc.want)
		}
	}

	procRoot := t.TempDir()
	// PID 4242 is a genuine blorple-bridge process.
	if err := os.MkdirAll(filepath.Join(procRoot, "4242"), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(procRoot, "4242", "cmdline"), []byte("/home/u/.local/bin/blorple-bridge\x00--port\x008765\x00"), 0o600); err != nil {
		t.Fatal(err)
	}
	// PID 5353 is a recycled PID running an unrelated command.
	if err := os.MkdirAll(filepath.Join(procRoot, "5353"), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(procRoot, "5353", "cmdline"), []byte("/usr/bin/node\x00server.js\x00"), 0o600); err != nil {
		t.Fatal(err)
	}

	signalled := 0
	send := func(pid int) error {
		signalled = pid
		return nil
	}

	if err := signalBridgeProcessWith(procRoot, 4242, send); err != nil {
		t.Fatalf("expected bridge PID to be signalled, got %v", err)
	}
	if signalled != 4242 {
		t.Fatalf("expected send(4242), got %d", signalled)
	}

	signalled = 0
	if err := signalBridgeProcessWith(procRoot, 5353, send); !errors.Is(err, ErrPIDNotBridge) {
		t.Fatalf("expected ErrPIDNotBridge for reused PID, got %v", err)
	}
	if signalled != 0 {
		t.Fatalf("must never signal unrelated process, but send(%d) was called", signalled)
	}

	if err := signalBridgeProcessWith(procRoot, 999999, send); !errors.Is(err, ErrPIDNotBridge) {
		t.Fatalf("expected ErrPIDNotBridge for missing PID, got %v", err)
	}
	if err := signalBridgeProcessWith(procRoot, os.Getpid(), send); !errors.Is(err, ErrPIDNotBridge) {
		t.Fatalf("expected ErrPIDNotBridge for own PID, got %v", err)
	}
}

func TestDetectProot(t *testing.T) {
	// 2. TracerPid != 0 with tracer comm == proot
	procRoot := t.TempDir()
	_ = os.MkdirAll(filepath.Join(procRoot, "self"), 0o755)
	_ = os.MkdirAll(filepath.Join(procRoot, "777"), 0o755)
	_ = os.WriteFile(filepath.Join(procRoot, "self", "status"), []byte("Name:\tblorple-bridge\nTracerPid:\t777\n"), 0o600)
	_ = os.WriteFile(filepath.Join(procRoot, "777", "comm"), []byte("proot\n"), 0o600)
	if in, _ := detectProotIn(procRoot); !in {
		t.Fatalf("expected TracerPid pointing to proot comm to trigger detection")
	}

	// 3. TracerPid != 0 with debugger (gdb) and non-Termux mounts must NOT trigger
	procGdb := t.TempDir()
	_ = os.MkdirAll(filepath.Join(procGdb, "self"), 0o755)
	_ = os.MkdirAll(filepath.Join(procGdb, "888"), 0o755)
	_ = os.WriteFile(filepath.Join(procGdb, "self", "status"), []byte("Name:\tblorple-bridge\nTracerPid:\t888\n"), 0o600)
	_ = os.WriteFile(filepath.Join(procGdb, "888", "comm"), []byte("gdb\n"), 0o600)
	_ = os.WriteFile(filepath.Join(procGdb, "self", "mounts"), []byte("/dev/sda1 / ext4 rw 0 0\n"), 0o600)
	if in, reason := detectProotIn(procGdb); in {
		t.Fatalf("expected gdb tracer not to false-positive as proot, got reason=%q", reason)
	}

	// 4. TracerPid != 0 with Termux mount info triggers
	_ = os.WriteFile(filepath.Join(procGdb, "self", "mounts"), []byte("none /data/data/com.termux/files/usr tmpfs rw 0 0\n"), 0o600)
	if in, _ := detectProotIn(procGdb); !in {
		t.Fatalf("expected TracerPid + Termux mounts to trigger proot detection")
	}

	// 5. TracerPid == 0 -> false
	procClean := t.TempDir()
	_ = os.MkdirAll(filepath.Join(procClean, "self"), 0o755)
	_ = os.WriteFile(filepath.Join(procClean, "self", "status"), []byte("Name:\tblorple-bridge\nTracerPid:\t0\n"), 0o600)
	if in, reason := detectProotIn(procClean); in {
		t.Fatalf("expected clean environment not to detect proot, got reason=%q", reason)
	}
}

func TestCountProcPIDEntriesAndSameUID(t *testing.T) {
	procRoot := t.TempDir()
	for _, dir := range []string{"100", "200", "300", "self", "net"} {
		if err := os.MkdirAll(filepath.Join(procRoot, dir), 0o755); err != nil {
			t.Fatal(err)
		}
	}
	// Only 100 and 200 have readable stat files (300 simulates exited/unreadable PID).
	_ = os.WriteFile(filepath.Join(procRoot, "100", "stat"), []byte("100 (sh) S 1\n"), 0o600)
	_ = os.WriteFile(filepath.Join(procRoot, "200", "stat"), []byte("200 (node) S 100\n"), 0o600)
	_ = os.WriteFile(filepath.Join(procRoot, "self", "stat"), []byte("200 (self) R 1\n"), 0o600)

	count, err := countProcPIDEntries(procRoot, nil)
	if err != nil {
		t.Fatalf("countProcPIDEntries failed: %v", err)
	}
	if count != 2 {
		t.Fatalf("expected 2 numeric PID entries with stat, got %d", count)
	}

	// UID filter excluding entries
	filtered, err := countProcPIDEntries(procRoot, func(info os.FileInfo) bool {
		return info.Size() > 14 // only 200/stat ("200 (node) S 100\n" is 17 bytes)
	})
	if err != nil {
		t.Fatalf("filtered countProcPIDEntries failed: %v", err)
	}
	if filtered != 1 {
		t.Fatalf("expected 1 filtered entry, got %d", filtered)
	}

	if runtime.GOOS == "linux" || runtime.GOOS == "android" {
		if got := sameUIDProcessCount(); got < 1 {
			t.Fatalf("expected at least 1 same-UID process on %s, got %d", runtime.GOOS, got)
		}
	}
}
