package main

import (
	"os"
	"os/exec"
	"strings"
)

func detectRuntimeBackend() string {
	if os.Getenv("TERMUX_VERSION") != "" || strings.Contains(os.Getenv("PREFIX"), "com.termux") {
		return "termux"
	}
	if _, err := os.Stat("/etc/debian_version"); err == nil {
		if _, vmErr := os.Stat("/dev/virtio-ports"); vmErr == nil {
			return "avf_linux"
		}
		if strings.Contains(strings.ToLower(os.Getenv("USER")), "droid") {
			return "avf_linux"
		}
		return "linux"
	}
	return "custom"
}

func tryAcquireWakeLock(backend string) bool {
	if backend != "termux" {
		return false
	}
	if path, err := exec.LookPath("termux-wake-lock"); err == nil {
		if err := exec.Command(path).Run(); err == nil {
			return true
		}
	}
	return false
}

func main() {
	os.Exit(newDefaultCLIApp().Run(os.Args[1:]))
}
