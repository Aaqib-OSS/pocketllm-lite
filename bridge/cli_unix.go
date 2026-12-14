//go:build linux || android

package main

import (
	"os"
	"os/exec"
	"syscall"
)

func configureDetachedCmd(cmd *exec.Cmd) {
	cmd.SysProcAttr = &syscall.SysProcAttr{
		Setsid: true,
	}
}

func osProcessAlive(pid int) bool {
	if pid <= 0 {
		return false
	}
	err := syscall.Kill(pid, 0)
	return err == nil || err == syscall.EPERM
}

func osTerminateBridgeProcess(pid int) error {
	return signalBridgeProcess(pid, syscall.SIGTERM)
}

func osForceKillBridgeProcess(pid int) error {
	return signalBridgeProcess(pid, syscall.SIGKILL)
}

func osFreeDiskBytes(path string) (uint64, error) {
	var st syscall.Statfs_t
	if err := syscall.Statfs(path, &st); err != nil {
		return 0, err
	}
	return st.Bavail * uint64(st.Bsize), nil
}

func osTryReleaseWakeLock(backend string) bool {
	if backend != "termux" {
		return false
	}
	if p, err := exec.LookPath("termux-wake-unlock"); err == nil {
		return exec.Command(p).Run() == nil
	}
	return false
}

func osShellForBootScript() string {
	if _, err := os.Stat("/data/data/com.termux/files/usr/bin/sh"); err == nil {
		return "/data/data/com.termux/files/usr/bin/sh"
	}
	return "/bin/sh"
}
