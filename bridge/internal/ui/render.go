package ui

import (
	"fmt"
	"regexp"
	"strings"
	"unicode/utf8"
)

const ansiReset = "\x1b[0m"

var (
	ansiPattern      = regexp.MustCompile(`\x1b\[[0-9;?]*[ -/]*[@-~]`)
	logTimePrefixRE  = regexp.MustCompile(`^(\d{4}/\d{2}/\d{2}\s+\d{2}:\d{2}:\d{2})(\s+)(.*)$`)
	logErrKeywordRE  = regexp.MustCompile(`(?i)\b(error|fatal|failed|panic|insecure)\b`)
	logWarnKeywordRE = regexp.MustCompile(`(?i)\b(warn|warning|retrying|interrupted)\b`)
)

// StripANSI removes CSI ANSI escape sequences from s.
func StripANSI(s string) string {
	return ansiPattern.ReplaceAllString(s, "")
}

// runeDisplayWidth returns an approximate terminal cell width for r.
func runeDisplayWidth(r rune) int {
	if r == '\t' {
		return 2
	}
	if r < 0x20 || (r >= 0x7f && r < 0xa0) {
		return 0
	}
	// Combining marks
	if (r >= 0x0300 && r <= 0x036F) || (r >= 0xFE00 && r <= 0xFE0F) {
		return 0
	}
	// Common emoji & wide symbols used in CLI output
	if r == '✨' || (r >= 0x1F300 && r <= 0x1FAFF) || (r >= 0x2E80 && r <= 0x9FFF) || (r >= 0xAC00 && r <= 0xD7A3) {
		return 2
	}
	return 1
}

// VisibleWidth returns the display width of s after stripping ANSI escape codes.
func VisibleWidth(s string) int {
	clean := StripANSI(s)
	w := 0
	for _, r := range clean {
		w += runeDisplayWidth(r)
	}
	return w
}

// TruncateVisible truncates plain text to fit within maxCols display columns,
// appending an ellipsis if shortened.
func TruncateVisible(s string, maxCols int, ascii bool) string {
	if maxCols <= 0 {
		return ""
	}
	if VisibleWidth(s) <= maxCols {
		return s
	}
	ell := "…"
	ellW := 1
	if ascii {
		ell = "..."
		ellW = 3
	}
	if maxCols <= ellW {
		return ell[:maxCols]
	}
	limit := maxCols - ellW
	var b strings.Builder
	cur := 0
	for _, r := range s {
		rw := runeDisplayWidth(r)
		if cur+rw > limit {
			break
		}
		b.WriteRune(r)
		cur += rw
	}
	b.WriteString(ell)
	return b.String()
}

// ShortenMiddle shortens s in the middle (e.g. "blrp_1a2b…9f8e7d") to fit maxCols.
func ShortenMiddle(s string, maxCols int, ascii bool) string {
	if maxCols <= 0 {
		return ""
	}
	runes := []rune(s)
	if len(runes) <= maxCols {
		return s
	}
	ell := "…"
	ellLen := 1
	if ascii {
		ell = "..."
		ellLen = 3
	}
	if maxCols <= ellLen+2 {
		return TruncateVisible(s, maxCols, ascii)
	}
	avail := maxCols - ellLen
	head := (avail + 1) / 2
	tail := avail - head
	return string(runes[:head]) + ell + string(runes[len(runes)-tail:])
}

// Symbols

func (r *Renderer) DoneSym() string {
	if r.ASCII {
		return "[ok]"
	}
	return "✔"
}

func (r *Renderer) FailSym() string {
	if r.ASCII {
		return "[x]"
	}
	return "✖"
}

func (r *Renderer) WarnSym() string {
	return "!"
}

func (r *Renderer) BrandSym() string {
	if r.ASCII {
		return "*"
	}
	return "◆"
}

func (r *Renderer) TreeSym() string {
	if r.ASCII {
		return "|-"
	}
	return "└"
}

func (r *Renderer) SpinnerFrames() []string {
	if r.ASCII {
		return []string{"|", "/", "-", "\\"}
	}
	return []string{"⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"}
}

// ANSI color helpers

func (r *Renderer) fgCode(c ColorSpec) string {
	switch r.Level {
	case ColorTrueColor:
		return fmt.Sprintf("\x1b[38;2;%d;%d;%dm", c.R, c.G, c.B)
	case Color256:
		return fmt.Sprintf("\x1b[38;5;%dm", c.ANSI256)
	case Color16:
		return fmt.Sprintf("\x1b[%dm", c.ANSI16)
	default:
		return ""
	}
}

// Color applies foreground color c to text (no-op in plain mode).
func (r *Renderer) Color(c ColorSpec, text string) string {
	if r.Level == ColorNone || text == "" {
		return text
	}
	return r.fgCode(c) + text + ansiReset
}

// BoldColor applies bold + foreground color c to text (no-op in plain mode).
func (r *Renderer) BoldColor(c ColorSpec, text string) string {
	if r.Level == ColorNone || text == "" {
		return text
	}
	return "\x1b[1m" + r.fgCode(c) + text + ansiReset
}

// Bold applies bold weight to text (no-op in plain mode).
func (r *Renderer) Bold(text string) string {
	if r.Level == ColorNone || text == "" {
		return text
	}
	return "\x1b[1m" + text + ansiReset
}

// Muted renders secondary text in the muted palette token.
func (r *Renderer) Muted(text string) string {
	return r.Color(ColorMuted, text)
}

// Gradient paints text across the Blorple brand gradient (purple -> pink -> blue)
// in TrueColor/256/16 terminals, or returns plain text when ColorNone.
func (r *Renderer) Gradient(text string) string {
	if r.Level == ColorNone || text == "" {
		return text
	}
	stops := []ColorSpec{ColorPurple, ColorPink, ColorBlue}
	if r.Level == Color16 {
		return r.BoldColor(ColorPurple, text)
	}
	runes := []rune(text)
	n := len(runes)
	if n <= 1 {
		return r.BoldColor(ColorPurple, text)
	}
	var b strings.Builder
	b.WriteString("\x1b[1m")
	for i, ch := range runes {
		if ch == ' ' {
			b.WriteRune(ch)
			continue
		}
		pos := float64(i) / float64(n-1)
		if r.Level == Color256 {
			idx := int(pos * float64(len(stops)-1))
			if idx >= len(stops) {
				idx = len(stops) - 1
			}
			b.WriteString(fmt.Sprintf("\x1b[38;5;%dm", stops[idx].ANSI256))
			b.WriteRune(ch)
			continue
		}
		// TrueColor linear interpolation between stops[0] -> stops[1] -> stops[2]
		var c0, c1 ColorSpec
		var t float64
		if pos < 0.5 {
			c0, c1 = stops[0], stops[1]
			t = pos * 2
		} else {
			c0, c1 = stops[1], stops[2]
			t = (pos - 0.5) * 2
		}
		cr := uint8(float64(c0.R) + (float64(c1.R)-float64(c0.R))*t)
		cg := uint8(float64(c0.G) + (float64(c1.G)-float64(c0.G))*t)
		cb := uint8(float64(c0.B) + (float64(c1.B)-float64(c0.B))*t)
		b.WriteString(fmt.Sprintf("\x1b[38;2;%d;%d;%dm", cr, cg, cb))
		b.WriteRune(ch)
	}
	b.WriteString(ansiReset)
	return b.String()
}

// Line helpers for single-line CLI messages (start, stop, update, pair)

func (r *Renderer) SuccessLine(msg string) string {
	return r.Color(ColorSuccess, r.DoneSym()) + " " + msg
}

func (r *Renderer) WarnLine(msg string) string {
	return r.Color(ColorWarn, r.WarnSym()) + " " + msg
}

func (r *Renderer) ErrorLine(msg string) string {
	return r.Color(ColorError, r.FailSym()) + " " + msg
}

// Box renders a rounded border box when !Plain and Width >= 40, or clean
// borderless lines when Plain or Width < 40.
func (r *Renderer) Box(title string, lines []string, border ColorSpec) string {
	if r.Plain || r.Width < 40 {
		var b strings.Builder
		if title != "" {
			if r.Plain {
				b.WriteString(StripANSI(title))
			} else {
				b.WriteString(title)
			}
			b.WriteByte('\n')
		}
		for _, ln := range lines {
			b.WriteString(ln)
			b.WriteByte('\n')
		}
		return b.String()
	}

	boxWidth := r.Width
	if boxWidth > 56 {
		boxWidth = 56
	}
	inner := boxWidth - 4 // "│ " + content + " │"

	tl, tr, bl, br, h, v := "╭", "╮", "╰", "╯", "─", "│"
	if r.ASCII {
		tl, tr, bl, br, h, v = "+", "+", "+", "+", "-", "|"
	}

	var b strings.Builder
	// Top border
	if title != "" {
		titleVis := VisibleWidth(title)
		// "╭─ " + title + " " + fill + "╮"
		fill := boxWidth - 5 - titleVis
		if fill < 1 {
			fill = 1
		}
		b.WriteString(r.Color(border, tl+h+" "))
		b.WriteString(title)
		b.WriteString(r.Color(border, " "+strings.Repeat(h, fill)+tr))
		b.WriteByte('\n')
	} else {
		b.WriteString(r.Color(border, tl+strings.Repeat(h, boxWidth-2)+tr))
		b.WriteByte('\n')
	}

	// Body lines
	for _, ln := range lines {
		vis := VisibleWidth(ln)
		out := ln
		if vis > inner {
			// Truncate safely on plain string to avoid cutting inside an ANSI escape.
			out = TruncateVisible(StripANSI(ln), inner, r.ASCII)
			vis = VisibleWidth(out)
		}
		pad := inner - vis
		if pad < 0 {
			pad = 0
		}
		b.WriteString(r.Color(border, v))
		b.WriteByte(' ')
		b.WriteString(out)
		if pad > 0 {
			b.WriteString(strings.Repeat(" ", pad))
		}
		b.WriteByte(' ')
		b.WriteString(r.Color(border, v))
		b.WriteByte('\n')
	}

	// Bottom border
	b.WriteString(r.Color(border, bl+strings.Repeat(h, boxWidth-2)+br))
	b.WriteByte('\n')
	return b.String()
}

// WrapWords wraps plain text into lines of at most maxCols display columns.
func WrapWords(text string, maxCols int) []string {
	if maxCols < 12 {
		maxCols = 12
	}
	text = strings.TrimSpace(text)
	if text == "" {
		return nil
	}
	words := strings.Fields(text)
	var out []string
	var cur strings.Builder
	curW := 0
	for _, w := range words {
		ww := VisibleWidth(w)
		if curW == 0 {
			if ww > maxCols {
				// Hard-split overly long token (e.g. long URL or path)
				rem := w
				for VisibleWidth(rem) > maxCols {
					var chunk strings.Builder
					cw := 0
					for len(rem) > 0 {
						ru, sz := utf8.DecodeRuneInString(rem)
						rw := runeDisplayWidth(ru)
						if cw+rw > maxCols && cw > 0 {
							break
						}
						chunk.WriteRune(ru)
						cw += rw
						rem = rem[sz:]
					}
					out = append(out, chunk.String())
				}
				if rem != "" {
					cur.WriteString(rem)
					curW = VisibleWidth(rem)
				}
			} else {
				cur.WriteString(w)
				curW = ww
			}
			continue
		}
		if curW+1+ww <= maxCols {
			cur.WriteByte(' ')
			cur.WriteString(w)
			curW += 1 + ww
		} else {
			out = append(out, cur.String())
			cur.Reset()
			if ww > maxCols {
				rem := w
				for VisibleWidth(rem) > maxCols {
					var chunk strings.Builder
					cw := 0
					for len(rem) > 0 {
						ru, sz := utf8.DecodeRuneInString(rem)
						rw := runeDisplayWidth(ru)
						if cw+rw > maxCols && cw > 0 {
							break
						}
						chunk.WriteRune(ru)
						cw += rw
						rem = rem[sz:]
					}
					out = append(out, chunk.String())
				}
				cur.WriteString(rem)
				curW = VisibleWidth(rem)
			} else {
				cur.WriteString(w)
				curW = ww
			}
		}
	}
	if cur.Len() > 0 {
		out = append(out, cur.String())
	}
	return out
}

// Help formatting (exact B2 help text in plain mode; styled identical wording in color mode)

type helpRow struct {
	cmd  string
	desc string
}

var (
	everydayHelpRows = []helpRow{
		{"start", "Start the bridge"},
		{"stop", "Stop the bridge"},
		{"restart", "Stop, then start"},
		{"status", "Is it running? Version, port, jobs"},
		{"logs [-f]", "Show the log (-f to follow)"},
		{"pair", "Open Blorple and pair again"},
	}
	setupHelpRows = []helpRow{
		{"agents", "Add or change coding agents"},
		{"update", "Install the newest bridge"},
		{"autostart on|off", "Start after reboot (needs Termux:Boot)"},
		{"doctor", "Check setup and fix common problems"},
		{"token rotate", "New access key (pair again after)"},
		{"uninstall", "Remove the bridge (keeps your workspace)"},
	}
	metaHelpRows = []helpRow{
		{"help [command]", "This list, or help for one command"},
		{"version", "Show the version"},
	}
)

// FormatHelp returns the canonical B2 help text. In plain mode it is byte-for-byte
// identical to the B2 specification; in color mode it styles the exact same words.
func (r *Renderer) FormatHelp(version string) string {
	var b strings.Builder
	writeRow := func(row helpRow) {
		pad := 17 - len(row.cmd)
		if pad < 1 {
			pad = 1
		}
		if r.Level == ColorNone {
			fmt.Fprintf(&b, "  %s%s%s\n", row.cmd, strings.Repeat(" ", pad), row.desc)
			return
		}
		b.WriteString("  ")
		b.WriteString(r.BoldColor(ColorBlue, row.cmd))
		b.WriteString(strings.Repeat(" ", pad))
		b.WriteString(row.desc)
		b.WriteByte('\n')
	}

	if r.Level == ColorNone {
		fmt.Fprintf(&b, "Blorple bridge %s: connects the Blorple app to Termux.\n\n", version)
		b.WriteString("Usage: blorple <command> [options]\n\n")
		b.WriteString("Everyday\n")
		for _, row := range everydayHelpRows {
			writeRow(row)
		}
		b.WriteString("\nSetup\n")
		for _, row := range setupHelpRows {
			writeRow(row)
		}
		b.WriteByte('\n')
		for _, row := range metaHelpRows {
			writeRow(row)
		}
		b.WriteString("\nExample: blorple start\n")
		return b.String()
	}

	b.WriteString(r.Gradient("Blorple bridge "+version) + r.Muted(": connects the Blorple app to Termux.") + "\n\n")
	b.WriteString(r.Muted("Usage: ") + r.Bold("blorple <command> [options]") + "\n\n")
	b.WriteString(r.BoldColor(ColorPurple, "Everyday") + "\n")
	for _, row := range everydayHelpRows {
		writeRow(row)
	}
	b.WriteString("\n" + r.BoldColor(ColorPurple, "Setup") + "\n")
	for _, row := range setupHelpRows {
		writeRow(row)
	}
	b.WriteByte('\n')
	for _, row := range metaHelpRows {
		writeRow(row)
	}
	b.WriteString("\n" + r.Muted("Example: ") + r.BoldColor(ColorSuccess, "blorple start") + "\n")
	return b.String()
}

// StatusView holds the fields rendered by `blorple status`.
type StatusView struct {
	Running         bool
	PID             int
	PIDAlive        bool
	HealthErr       string
	Uptime          string
	Port            int
	Version         string
	LatestVersion   string
	UpdateAvailable bool
	ActiveJobs      int
	ActiveAgents    int
	WakeLockActive  bool
	Backend         string
}

// FormatStatus renders the status card (boxed with colors in TTY >= 40 cols,
// clean plain text in plain mode or narrow terminals).
func (r *Renderer) FormatStatus(v StatusView) string {
	verText := v.Version
	if v.UpdateAvailable && v.LatestVersion != "" {
		verText = fmt.Sprintf("%s (update %s available: blorple update)", v.Version, v.LatestVersion)
	}

	if r.Plain {
		var b strings.Builder
		if !v.Running {
			b.WriteString("Status:   stopped\n")
			if v.PIDAlive && v.PID > 0 {
				fmt.Fprintf(&b, "PID:      %d (not responding to /v1/health: %s)\n", v.PID, v.HealthErr)
			}
			fmt.Fprintf(&b, "Port:     127.0.0.1:%d\n", v.Port)
			fmt.Fprintf(&b, "Version:  %s\n", verText)
			b.WriteString("Start it with: blorple start\n")
			return b.String()
		}
		b.WriteString("Status:   running\n")
		if v.PID > 0 {
			fmt.Fprintf(&b, "PID:      %d\n", v.PID)
		}
		fmt.Fprintf(&b, "Uptime:   %s\n", v.Uptime)
		fmt.Fprintf(&b, "Port:     127.0.0.1:%d\n", v.Port)
		fmt.Fprintf(&b, "Version:  %s\n", verText)
		b.WriteString("Health:   ok\n")
		fmt.Fprintf(&b, "Jobs:     %d running\n", v.ActiveJobs)
		fmt.Fprintf(&b, "Agents:   %d sessions\n", v.ActiveAgents)
		if v.WakeLockActive {
			b.WriteString("WakeLock: active\n")
		} else {
			b.WriteString("WakeLock: off\n")
		}
		if v.Backend == "termux" {
			b.WriteString("Battery:  Set Termux Battery to Unrestricted so Android does not pause the bridge.\n")
		}
		return b.String()
	}

	// Styled card mode
	var lines []string
	border := ColorPurple
	title := r.Color(ColorPurple, r.BrandSym()) + " " + r.Gradient("Blorple bridge")
	if !v.Running {
		border = ColorError
		lines = append(lines, r.Color(ColorError, r.FailSym())+" "+r.Muted("Status:   ")+r.BoldColor(ColorError, "stopped"))
		if v.PIDAlive && v.PID > 0 {
			lines = append(lines, "  "+r.Muted("PID:      ")+fmt.Sprintf("%d (unhealthy)", v.PID))
		}
		lines = append(lines, "  "+r.Muted("Port:     ")+fmt.Sprintf("127.0.0.1:%d", v.Port))
		verVal := v.Version
		if v.UpdateAvailable && v.LatestVersion != "" {
			verVal = fmt.Sprintf("%s -> %s", v.Version, v.LatestVersion)
		}
		lines = append(lines, "  "+r.Muted("Version:  ")+verVal)
		var out strings.Builder
		out.WriteString(r.Box(title, lines, border))
		out.WriteString(" " + r.Muted("Start it with: ") + r.BoldColor(ColorSuccess, "blorple start") + "\n")
		return out.String()
	}

	lines = append(lines, r.Color(ColorSuccess, r.DoneSym())+" "+r.Muted("Status:   ")+r.BoldColor(ColorSuccess, "running"))
	if v.PID > 0 {
		lines = append(lines, "  "+r.Muted("PID:      ")+fmt.Sprintf("%d", v.PID))
	}
	lines = append(lines, "  "+r.Muted("Uptime:   ")+v.Uptime)
	lines = append(lines, "  "+r.Muted("Port:     ")+r.Color(ColorBlue, fmt.Sprintf("127.0.0.1:%d", v.Port)))
	if v.UpdateAvailable && v.LatestVersion != "" {
		lines = append(lines, "  "+r.Muted("Version:  ")+v.Version+" "+r.Color(ColorWarn, "("+v.LatestVersion+" avail)"))
	} else {
		lines = append(lines, "  "+r.Muted("Version:  ")+v.Version)
	}
	lines = append(lines, "  "+r.Muted("Health:   ")+r.Color(ColorSuccess, "ok"))
	lines = append(lines, "  "+r.Muted("Jobs:     ")+fmt.Sprintf("%d running", v.ActiveJobs))
	lines = append(lines, "  "+r.Muted("Agents:   ")+fmt.Sprintf("%d sessions", v.ActiveAgents))
	if v.WakeLockActive {
		lines = append(lines, "  "+r.Muted("WakeLock: ")+r.Color(ColorSuccess, "active"))
	} else {
		lines = append(lines, "  "+r.Muted("WakeLock: ")+r.Muted("off"))
	}

	var out strings.Builder
	out.WriteString(r.Box(title, lines, border))
	if v.UpdateAvailable && v.LatestVersion != "" {
		out.WriteString(" " + r.Color(ColorWarn, r.WarnSym()) + " Update " + v.LatestVersion + ": " + r.Bold("blorple update") + "\n")
	}
	if v.Backend == "termux" {
		out.WriteString(" " + r.Muted("Battery: set Termux to Unrestricted.") + "\n")
	}
	return out.String()
}

// DoctorKind classifies a doctor diagnostic check result.
type DoctorKind int

const (
	DoctorOK DoctorKind = iota
	DoctorWarn
	DoctorFail
)

// DoctorItem represents a single check in `blorple doctor`.
type DoctorItem struct {
	Kind   DoctorKind
	Label  string
	Detail string
	Fix    string
}

// FormatDoctor renders the doctor diagnostic checklist with ✔ / ! / ✖ symbols
// and a dimmed/indented fix line per warning or failure.
func (r *Renderer) FormatDoctor(version, backend string, items []DoctorItem, problems int) string {
	var b strings.Builder
	header := fmt.Sprintf("Blorple doctor (v%s · %s)", version, backend)
	if r.ASCII {
		header = fmt.Sprintf("Blorple doctor (v%s, %s)", version, backend)
	}
	if r.Level == ColorNone {
		b.WriteString(r.BrandSym() + " " + header + "\n\n")
	} else {
		b.WriteString(r.Color(ColorPurple, r.BrandSym()) + " " + r.Gradient(header) + "\n\n")
	}

	maxW := r.Width
	if maxW < 28 {
		maxW = 28
	}

	for _, it := range items {
		var sym string
		var col ColorSpec
		switch it.Kind {
		case DoctorOK:
			sym = r.DoneSym()
			col = ColorSuccess
		case DoctorWarn:
			sym = r.WarnSym()
			col = ColorWarn
		case DoctorFail:
			sym = r.FailSym()
			col = ColorError
		}

		// Format " <sym> <Label>  <Detail>" wrapping nicely if narrow
		prefix := " " + r.Color(col, sym) + " "
		prefixVis := 2 + VisibleWidth(sym)
		labelStyled := r.Bold(it.Label)
		linePlain := it.Label + "  " + it.Detail
		if r.Plain || prefixVis+VisibleWidth(linePlain) <= maxW {
			b.WriteString(prefix + labelStyled + "  " + r.Muted(it.Detail) + "\n")
		} else {
			b.WriteString(prefix + labelStyled + "\n")
			for _, wl := range WrapWords(it.Detail, maxW-4) {
				b.WriteString("   " + r.Muted(wl) + "\n")
			}
		}

		if it.Fix != "" {
			tree := r.TreeSym()
			if r.Plain {
				b.WriteString("   " + tree + " Fix: " + it.Fix + "\n")
			} else {
				wrapped := WrapWords("Fix: "+it.Fix, maxW-5)
				for i, wl := range wrapped {
					if i == 0 {
						b.WriteString("   " + r.Muted(tree+" ") + r.Color(col, wl) + "\n")
					} else {
						b.WriteString("     " + r.Color(col, wl) + "\n")
					}
				}
			}
		}
	}

	b.WriteByte('\n')
	if problems > 0 {
		msg := fmt.Sprintf("Found %d problem(s).", problems)
		b.WriteString(" " + r.Color(ColorError, r.FailSym()) + " " + r.BoldColor(ColorError, msg) + "\n")
	} else {
		msg := "All critical checks passed."
		b.WriteString(" " + r.Color(ColorSuccess, r.DoneSym()) + " " + r.BoldColor(ColorSuccess, msg) + "\n")
	}
	return b.String()
}

// FormatLogLine highlights timestamps and severity keywords in bridge.log lines
// when colors are active; returns line unchanged in plain mode.
func (r *Renderer) FormatLogLine(line string) string {
	if r.Level == ColorNone {
		return line
	}
	prefix := ""
	rest := line
	if m := logTimePrefixRE.FindStringSubmatch(line); len(m) == 4 {
		prefix = r.Muted(m[1]) + m[2]
		rest = m[3]
	}

	rest = strings.ReplaceAll(rest, "[blorple-bridge]", r.Color(ColorPurple, "[blorple-bridge]"))

	switch {
	case logErrKeywordRE.MatchString(rest):
		return prefix + r.Color(ColorError, rest)
	case logWarnKeywordRE.MatchString(rest):
		return prefix + r.Color(ColorWarn, rest)
	default:
		return prefix + rest
	}
}
