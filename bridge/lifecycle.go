package main

import (
	"bytes"
	"errors"
	"fmt"
	"log"
	"os"
	"path"
	"path/filepath"
	"strconv"
	"strings"
	"time"
)

const (
	phantomProcessLimit         = 32
	phantomProcessWarnThreshold = 24
)

var (
	ErrInsecureTokenFile   = errors.New("insecure token file permissions")
	ErrBridgeAlreadyLocked = errors.New("another blorple-bridge instance holds the lock")
	ErrPIDNotBridge        = errors.New("process is not blorple-bridge")
	ErrRunningInsideProot  = errors.New("Run this in Termux, not inside the Debian container.")
)

func defaultConfigDir() string {
	if override := strings.TrimSpace(os.Getenv("BLORPLE_CONFIG_DIR")); override != "" {
		return override
	}
	if homeDir, err := os.UserHomeDir(); err == nil && homeDir != "" {
		return filepath.Join(homeDir, ".config", "blorple-bridge")
	}
	return ""
}

func defaultTokenFile(configDir string) string {
	if configDir == "" {
		return ""
	}
	return filepath.Join(configDir, "token")
}

func defaultLockFile(configDir string) string {
	if configDir == "" {
		return ""
	}
	return filepath.Join(configDir, "bridge.lock")
}

func defaultJobsHistoryFile(configDir string) string {
	if configDir == "" {
		return ""
	}
	return filepath.Join(configDir, "jobs.jsonl")
}

// validateTokenFileMode enforces mode 0600 on the token file and returns an
// actionable error with the chmod 600 fix. It never includes the token value.
func validateTokenFileMode(tokenPath string, perm os.FileMode) error {
	if perm != 0o600 {
		return fmt.Errorf("%w: %s has mode %04o; run: chmod 600 %s", ErrInsecureTokenFile, tokenPath, perm, tokenPath)
	}
	return nil
}

// writeTokenFileAtomic writes token to tokenPath via a mode-0600 sibling temp
// file and atomic rename so the file is never observable with loose permissions
// or partial contents. Errors never include the token.
func writeTokenFileAtomic(tokenPath, token string) error {
	dir := filepath.Dir(tokenPath)
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return fmt.Errorf("cannot create config directory %s: %w", dir, err)
	}

	tmp, err := os.CreateTemp(dir, ".token-*.tmp")
	if err != nil {
		return fmt.Errorf("cannot create temporary token file: %w", err)
	}
	tmpPath := tmp.Name()
	cleanup := true
	defer func() {
		if cleanup {
			_ = os.Remove(tmpPath)
		}
	}()

	_ = tmp.Chmod(0o600)
	if _, err := tmp.WriteString(token + "\n"); err != nil {
		_ = tmp.Close()
		return fmt.Errorf("cannot write token file: %w", err)
	}
	if err := tmp.Sync(); err != nil {
		_ = tmp.Close()
		return fmt.Errorf("cannot sync token file: %w", err)
	}
	if err := tmp.Close(); err != nil {
		return fmt.Errorf("cannot close token file: %w", err)
	}
	if err := os.Rename(tmpPath, tokenPath); err != nil {
		return fmt.Errorf("cannot install token file %s: %w", tokenPath, err)
	}
	cleanup = false
	return nil
}

// loadOrCreateTokenFile reads the Bearer token from tokenPath after verifying
// permissions (on Unix). If the file is missing or empty, it creates a new
// 256-bit token atomically with mode 0600.
func loadOrCreateTokenFile(tokenPath string) (string, bool, error) {
	if strings.TrimSpace(tokenPath) == "" {
		return "", false, errors.New("token file path is empty")
	}

	info, err := os.Stat(tokenPath)
	if err == nil {
		if info.IsDir() {
			return "", false, fmt.Errorf("token path %s is a directory", tokenPath)
		}
		if err := checkTokenFilePermissions(tokenPath, info.Mode().Perm()); err != nil {
			return "", false, err
		}
		data, readErr := os.ReadFile(tokenPath)
		if readErr != nil {
			return "", false, fmt.Errorf("cannot read token file %s: %w", tokenPath, readErr)
		}
		tok := strings.TrimSpace(string(data))
		if tok != "" {
			return tok, false, nil
		}
	} else if !errors.Is(err, os.ErrNotExist) {
		return "", false, fmt.Errorf("cannot stat token file %s: %w", tokenPath, err)
	}

	tok := "blrp_" + randomHex(32)
	if err := writeTokenFileAtomic(tokenPath, tok); err != nil {
		return "", false, err
	}
	return tok, true, nil
}

// resolveBridgeToken resolves the bridge authentication token in compatibility
// order:
//  1. explicit --token flag (backward compatibility for older installs)
//  2. explicit --token-file flag
//  3. BLORPLE_BRIDGE_TOKEN environment variable (backward compatibility)
//  4. default token file (~/.config/blorple-bridge/token)
//
// It never writes the token to any log or error message.
func resolveBridgeToken(
	tokenFlag, tokenFileFlag string,
	tokenFileExplicit bool,
	envToken string,
	logger *log.Logger,
) (string, bool, error) {
	if tok := strings.TrimSpace(tokenFlag); tok != "" {
		return tok, false, nil
	}
	if !tokenFileExplicit {
		if tok := strings.TrimSpace(envToken); tok != "" {
			return tok, false, nil
		}
	}

	tok, created, err := loadOrCreateTokenFile(tokenFileFlag)
	if err != nil {
		return "", false, err
	}
	if created {
		if logger == nil {
			logger = log.Default()
		}
		logger.Println("[blorple-bridge] New access key created. Run `blorple pair`.")
	}
	return tok, created, nil
}

// acquireBridgeLockWait retries briefly so a restart survives the old process
// still shutting down.
func acquireBridgeLockWait(lockPath string, wait time.Duration) (*BridgeLock, error) {
	deadline := time.Now().Add(wait)
	for {
		lock, err := AcquireBridgeLock(lockPath)
		if !errors.Is(err, ErrBridgeAlreadyLocked) || time.Now().After(deadline) {
			return lock, err
		}
		time.Sleep(200 * time.Millisecond)
	}
}

// cmdlineMatchesBridge reports whether raw NUL-delimited /proc/<pid>/cmdline
// bytes belong to a blorple-bridge server process (and not an unrelated program
// that merely has "blorple-bridge" in an argument).
func cmdlineMatchesBridge(raw []byte) bool {
	trimmed := bytes.TrimRight(raw, "\x00")
	if len(trimmed) == 0 {
		return false
	}
	parts := bytes.Split(trimmed, []byte{0})
	arg0 := strings.TrimSpace(string(parts[0]))
	if arg0 == "" {
		return false
	}
	base := path.Base(strings.ReplaceAll(arg0, "\\", "/"))
	if strings.Contains(base, "blorple-bridge") {
		return true
	}
	// Support starting the server via the "blorple" symlink (Phase 4):
	// only match "blorple serve ..." or flag-first "blorple --port ...", never
	// client commands like "blorple logs".
	if base == "blorple" && len(parts) >= 2 {
		arg1 := strings.TrimSpace(string(parts[1]))
		if arg1 == "serve" || strings.HasPrefix(arg1, "-") {
			return true
		}
	}
	return false
}

func isBridgeProcessInProc(procRoot string, pid int) bool {
	if pid <= 0 {
		return false
	}
	raw, err := os.ReadFile(filepath.Join(procRoot, strconv.Itoa(pid), "cmdline"))
	if err != nil {
		return false
	}
	return cmdlineMatchesBridge(raw)
}

func signalBridgeProcessWith(procRoot string, pid int, send func(int) error) error {
	if pid <= 0 || pid == os.Getpid() {
		return fmt.Errorf("%w: invalid pid %d", ErrPIDNotBridge, pid)
	}
	if !isBridgeProcessInProc(procRoot, pid) {
		return fmt.Errorf("%w: pid %d", ErrPIDNotBridge, pid)
	}
	return send(pid)
}

// detectProotIn reports whether the current process appears to be running
// inside a Termux proot container: proot ptraces its children, so TracerPid
// names it (corroborated by tracer comm/cmdline or Termux mounts so ordinary
// debuggers like gdb/dlv do not false-positive). PROOT_* environment variables
// are deliberately ignored: people export PROOT_NO_SECCOMP in plain Termux.
func detectProotIn(procRoot string) (bool, string) {
	if procRoot == "" {
		return false, ""
	}
	statusBytes, err := os.ReadFile(filepath.Join(procRoot, "self", "status"))
	if err != nil {
		return false, ""
	}
	tracerPID := parseTracerPID(statusBytes)
	if tracerPID <= 0 {
		return false, ""
	}

	tracerDir := filepath.Join(procRoot, strconv.Itoa(tracerPID))
	if comm, err := os.ReadFile(filepath.Join(tracerDir, "comm")); err == nil {
		if strings.Contains(strings.ToLower(string(comm)), "proot") {
			return true, "tracer:comm"
		}
	}
	if cmdline, err := os.ReadFile(filepath.Join(tracerDir, "cmdline")); err == nil {
		if strings.Contains(strings.ToLower(string(cmdline)), "proot") {
			return true, "tracer:cmdline"
		}
	}
	for _, mountFile := range []string{"mountinfo", "mounts"} {
		if data, err := os.ReadFile(filepath.Join(procRoot, "self", mountFile)); err == nil {
			if strings.Contains(string(data), "/data/data/com.termux") {
				return true, "tracer:termux-mount"
			}
		}
	}
	return false, ""
}

func parseTracerPID(status []byte) int {
	for _, line := range strings.Split(string(status), "\n") {
		if !strings.HasPrefix(line, "TracerPid:") {
			continue
		}
		val := strings.TrimSpace(strings.TrimPrefix(line, "TracerPid:"))
		pid, err := strconv.Atoi(val)
		if err != nil {
			return 0
		}
		return pid
	}
	return 0
}

func isRunningInsideProot() bool {
	inProot, _ := detectProotIn("/proc")
	return inProot
}

func isAllDigits(s string) bool {
	if s == "" {
		return false
	}
	for i := 0; i < len(s); i++ {
		if s[i] < '0' || s[i] > '9' {
			return false
		}
	}
	return true
}

// countProcPIDEntries scans numeric PID entries under procRoot whose
// <pid>/stat file is readable and satisfies matchUID (when non-nil).
func countProcPIDEntries(procRoot string, matchUID func(os.FileInfo) bool) (int, error) {
	entries, err := os.ReadDir(procRoot)
	if err != nil {
		return 0, err
	}
	count := 0
	for _, e := range entries {
		name := e.Name()
		if !isAllDigits(name) {
			continue
		}
		info, err := os.Stat(filepath.Join(procRoot, name, "stat"))
		if err != nil {
			continue
		}
		if matchUID != nil && !matchUID(info) {
			continue
		}
		count++
	}
	return count, nil
}
