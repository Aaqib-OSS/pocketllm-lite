//go:build linux || android

package main

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
)

func checkTokenFilePermissions(tokenPath string, perm os.FileMode) error {
	return validateTokenFileMode(tokenPath, perm)
}

// BridgeLock holds an exclusive advisory flock(2) on bridge.lock for the
// lifetime of the bridge server process. The kernel releases it automatically
// if the process crashes or receives SIGKILL.
type BridgeLock struct {
	path string
	file *os.File
}

func AcquireBridgeLock(lockPath string) (*BridgeLock, error) {
	if strings.TrimSpace(lockPath) == "" {
		return nil, errors.New("lock file path is empty")
	}
	if err := os.MkdirAll(filepath.Dir(lockPath), 0o700); err != nil {
		return nil, fmt.Errorf("cannot create lock directory: %w", err)
	}
	f, err := os.OpenFile(lockPath, os.O_CREATE|os.O_RDWR, 0o600)
	if err != nil {
		return nil, fmt.Errorf("cannot open lock file %s: %w", lockPath, err)
	}
	if err := syscall.Flock(int(f.Fd()), syscall.LOCK_EX|syscall.LOCK_NB); err != nil {
		_ = f.Close()
		if errors.Is(err, syscall.EWOULDBLOCK) || errors.Is(err, syscall.EAGAIN) {
			return nil, fmt.Errorf("%w (%s)", ErrBridgeAlreadyLocked, lockPath)
		}
		return nil, fmt.Errorf("cannot lock %s: %w", lockPath, err)
	}

	_ = f.Truncate(0)
	_, _ = f.Seek(0, 0)
	_, _ = fmt.Fprintf(f, "%d\n", os.Getpid())
	_ = f.Sync()

	return &BridgeLock{path: lockPath, file: f}, nil
}

func (l *BridgeLock) Release() error {
	if l == nil || l.file == nil {
		return nil
	}
	f := l.file
	l.file = nil
	_ = syscall.Flock(int(f.Fd()), syscall.LOCK_UN)
	return f.Close()
}

// IsBridgeLockHeld probes lockPath non-blockingly and returns whether another
// open handle holds the exclusive flock, along with the PID written to the file.
func IsBridgeLockHeld(lockPath string) (bool, int, error) {
	f, err := os.OpenFile(lockPath, os.O_RDWR, 0o600)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return false, 0, nil
		}
		return false, 0, err
	}
	defer f.Close()

	if err := syscall.Flock(int(f.Fd()), syscall.LOCK_EX|syscall.LOCK_NB); err != nil {
		if errors.Is(err, syscall.EWOULDBLOCK) || errors.Is(err, syscall.EAGAIN) {
			pid := readPIDFromFile(lockPath)
			return true, pid, nil
		}
		return false, 0, err
	}
	_ = syscall.Flock(int(f.Fd()), syscall.LOCK_UN)
	return false, 0, nil
}

func readPIDFromFile(p string) int {
	data, err := os.ReadFile(p)
	if err != nil {
		return 0
	}
	pid, err := strconv.Atoi(strings.TrimSpace(string(data)))
	if err != nil || pid <= 0 {
		return 0
	}
	return pid
}

func isBridgeProcess(pid int) bool {
	return isBridgeProcessInProc("/proc", pid)
}

func signalBridgeProcess(pid int, sig syscall.Signal) error {
	return signalBridgeProcessWith("/proc", pid, func(p int) error {
		return syscall.Kill(p, sig)
	})
}

func countSameUIDProcessesIn(procRoot string, uid int) (int, error) {
	return countProcPIDEntries(procRoot, func(info os.FileInfo) bool {
		st, ok := info.Sys().(*syscall.Stat_t)
		return ok && int(st.Uid) == uid
	})
}

func sameUIDProcessCount() int {
	n, err := countSameUIDProcessesIn("/proc", os.Getuid())
	if err != nil {
		return 0
	}
	return n
}
