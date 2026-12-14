//go:build !linux && !android && !windows

package ui

import "os"

func osTerminalWidth(f *os.File) int {
	return 0
}
