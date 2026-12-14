//go:build windows

package main

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"unsafe"
)

const (
	winLockfileFailImmediately = 0x00000001
	winLockfileExclusiveLock   = 0x00000002
	// Lock a high byte offset so other readers can still read the PID written
	// at offset 0 while exclusive lock contention still blocks cleanly.
	winBridgeLockByteOffset = 4096
)

var (
	modKernel32      = syscall.NewLazyDLL("kernel32.dll")
	procLockFileEx   = modKernel32.NewProc("LockFileEx")
	procUnlockFileEx = modKernel32.NewProc("UnlockFileEx")
)

// checkTokenFilePermissions skips POSIX permission checks on Windows where
// chmod 0600 bits do not map to NTFS ACLs.
func checkTokenFilePermissions(tokenPath string, perm os.FileMode) error {
	return nil
}

// BridgeLock holds an exclusive OS file lock on bridge.lock for the lifetime
// of the bridge server process.
type BridgeLock struct {
	path string
	file *os.File
}

func winLockRange(handle uintptr) error {
	var ov syscall.Overlapped
	ov.Offset = winBridgeLockByteOffset
	r1, _, err := procLockFileEx.Call(
		handle,
		uintptr(winLockfileExclusiveLock|winLockfileFailImmediately),
		0,
		1,
		0,
		uintptr(unsafe.Pointer(&ov)),
	)
	if r1 == 0 {
		return err
	}
	return nil
}

func winUnlockRange(handle uintptr) {
	var ov syscall.Overlapped
	ov.Offset = winBridgeLockByteOffset
	_, _, _ = procUnlockFileEx.Call(
		handle,
		0,
		1,
		0,
		uintptr(unsafe.Pointer(&ov)),
	)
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
	if err := winLockRange(f.Fd()); err != nil {
		_ = f.Close()
		return nil, fmt.Errorf("%w (%s): %v", ErrBridgeAlreadyLocked, lockPath, err)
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
	winUnlockRange(f.Fd())
	return f.Close()
}

func IsBridgeLockHeld(lockPath string) (bool, int, error) {
	f, err := os.OpenFile(lockPath, os.O_RDWR, 0o600)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return false, 0, nil
		}
		return false, 0, err
	}
	defer f.Close()

	if err := winLockRange(f.Fd()); err != nil {
		pid := readPIDFromFile(lockPath)
		return true, pid, nil
	}
	winUnlockRange(f.Fd())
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
	return false
}

func sameUIDProcessCount() int {
	return 0
}
