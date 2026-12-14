package ui

import (
	"io"
	"os"
	"strconv"
	"strings"
)

// ColorLevel represents the terminal's supported ANSI color depth.
type ColorLevel int

const (
	ColorNone ColorLevel = iota
	Color16
	Color256
	ColorTrueColor
)

// Options controls rendering explicitly (useful for tests and golden files).
type Options struct {
	Writer   io.Writer
	Level    ColorLevel
	Plain    bool
	ASCII    bool
	Width    int
	Animated bool
}

// Renderer formats styled or plain CLI output for a terminal width and capability level.
type Renderer struct {
	Writer   io.Writer
	Level    ColorLevel
	Plain    bool
	ASCII    bool
	Width    int
	Animated bool
}

// NewRenderer builds a Renderer from explicit Options.
func NewRenderer(opts Options) *Renderer {
	w := opts.Writer
	if w == nil {
		w = io.Discard
	}
	width := opts.Width
	if width <= 0 {
		width = 40
	}
	level := opts.Level
	animated := opts.Animated
	if opts.Plain {
		level = ColorNone
		animated = false
	}
	return &Renderer{
		Writer:   w,
		Level:    level,
		Plain:    opts.Plain,
		ASCII:    opts.ASCII,
		Width:    width,
		Animated: animated,
	}
}

// IsTerminal reports whether w is backed by a character-device terminal.
func IsTerminal(w io.Writer) bool {
	f, ok := w.(*os.File)
	if !ok || f == nil {
		return false
	}
	info, err := f.Stat()
	if err != nil {
		return false
	}
	return (info.Mode() & os.ModeCharDevice) != 0
}

// Detect inspects writer, environment variables, and terminal size to create a Renderer.
// Plain mode is forced when output is not a terminal, NO_COLOR is set, TERM=dumb,
// BLORPLE_NO_ANIM=1, BLORPLE_PLAIN=1, or forcePlain is true.
func Detect(w io.Writer, forcePlain bool) *Renderer {
	return DetectWithEnv(w, forcePlain, os.Getenv)
}

// DetectWithEnv is Detect with an injectable environment lookup (for unit tests).
func DetectWithEnv(w io.Writer, forcePlain bool, getenv func(string) string) *Renderer {
	isTTY := IsTerminal(w)
	term := strings.TrimSpace(getenv("TERM"))
	colorTerm := strings.ToLower(strings.TrimSpace(getenv("COLORTERM")))
	noColor := getenv("NO_COLOR") != ""
	noAnim := strings.TrimSpace(getenv("BLORPLE_NO_ANIM")) == "1"
	envPlain := strings.TrimSpace(getenv("BLORPLE_PLAIN")) == "1"

	plain := forcePlain || !isTTY || noColor || noAnim || envPlain || strings.EqualFold(term, "dumb")

	level := ColorNone
	if !plain {
		switch {
		case strings.Contains(colorTerm, "truecolor") || strings.Contains(colorTerm, "24bit"):
			level = ColorTrueColor
		case strings.Contains(strings.ToLower(term), "256color"):
			level = Color256
		default:
			level = Color16
		}
	}

	ascii := strings.TrimSpace(getenv("BLORPLE_ASCII")) == "1"
	if !ascii {
		locale := getenv("LC_ALL")
		if locale == "" {
			locale = getenv("LC_CTYPE")
		}
		if locale == "" {
			locale = getenv("LANG")
		}
		if locale != "" {
			lower := strings.ToLower(locale)
			if !strings.Contains(lower, "utf-8") && !strings.Contains(lower, "utf8") {
				ascii = true
			}
		}
	}

	width := 0
	if f, ok := w.(*os.File); ok && isTTY {
		width = osTerminalWidth(f)
	}
	if width <= 0 {
		if cols, err := strconv.Atoi(strings.TrimSpace(getenv("COLUMNS"))); err == nil && cols > 0 {
			width = cols
		}
	}
	if width <= 0 {
		width = 40
	}

	return &Renderer{
		Writer:   w,
		Level:    level,
		Plain:    plain,
		ASCII:    ascii,
		Width:    width,
		Animated: isTTY && !plain,
	}
}
