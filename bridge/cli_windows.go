//go:build windows

package main

import (
	"fmt"
	"os"
	"os/exec"
	"syscall"
	"unsafe"
)

const (
	winProcessQueryLimitedInfo = 0x1000
	winStillActive             = 259
	winCreateNewProcessGroup   = 0x00000200
	winDetachedProcess         = 0x00000008
)

var (
	procGetExitCodeProcess = modKernel32.NewProc("GetExitCodeProcess")
	procGetDiskFreeSpaceEx = modKernel32.NewProc("GetDiskFreeSpaceExW")
)

func configureDetachedCmd(cmd *exec.Cmd) {
	cmd.SysProcAttr = &syscall.SysProcAttr{
		CreationFlags: winCreateNewProcessGroup | winDetachedProcess,
	}
}

func osProcessAlive(pid int) bool {
	if pid <= 0 {
		return false
	}
	h, err := syscall.OpenProcess(winProcessQueryLimitedInfo, false, uint32(pid))
	if err != nil {
		return false
	}
	defer func() { _ = syscall.CloseHandle(h) }()

	var exitCode uint32
	r1, _, _ := procGetExitCodeProcess.Call(uintptr(h), uintptr(unsafe.Pointer(&exitCode)))
	if r1 == 0 {
		return false
	}
	return exitCode == winStillActive
}

func osTerminateBridgeProcess(pid int) error {
	if pid <= 0 || pid == os.Getpid() {
		return fmt.Errorf("%w: invalid pid %d", ErrPIDNotBridge, pid)
	}
	p, err := os.FindProcess(pid)
	if err != nil {
		return err
	}
	return p.Kill()
}

func osForceKillBridgeProcess(pid int) error {
	return osTerminateBridgeProcess(pid)
}

func osFreeDiskBytes(path string) (uint64, error) {
	ptr, err := syscall.UTF16PtrFromString(path)
	if err != nil {
		return 0, err
	}
	var freeAvail uint64
	var totalBytes uint64
	var totalFree uint64
	r1, _, callErr := procGetDiskFreeSpaceEx.Call(
		uintptr(unsafe.Pointer(ptr)),
		uintptr(unsafe.Pointer(&freeAvail)),
		uintptr(unsafe.Pointer(&totalBytes)),
		uintptr(unsafe.Pointer(&totalFree)),
	)
	if r1 == 0 {
		return 0, callErr
	}
	return freeAvail, nil
}

func osTryReleaseWakeLock(backend string) bool {
	return false
}

func osShellForBootScript() string {
	return "/bin/sh"
}
