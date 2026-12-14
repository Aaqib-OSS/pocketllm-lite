package ui

import (
	"bytes"
	"flag"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

var updateGolden = flag.Bool("update", false, "regenerate golden files in testdata/")

func assertGolden(t *testing.T, name, got string) {
	t.Helper()
	path := filepath.Join("testdata", name)
	if *updateGolden {
		if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(path, []byte(got), 0o644); err != nil {
			t.Fatal(err)
		}
		return
	}
	wantBytes, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("missing golden file %s (run with -update to create): %v", path, err)
	}
	want := strings.ReplaceAll(string(wantBytes), "\r\n", "\n")
	if got != want {
		t.Fatalf("golden mismatch for %s:\n--- got ---\n%q\n--- want ---\n%q", name, got, want)
	}
}

func TestGolden_HelpStatusDoctor(t *testing.T) {
	plain := NewRenderer(Options{Plain: true, Width: 40})
	color := NewRenderer(Options{Level: ColorTrueColor, Plain: false, Width: 40})

	// 1. Help
	helpPlain := plain.FormatHelp("1.3.0")
	helpColor := color.FormatHelp("1.3.0")
	if StripANSI(helpPlain) != helpPlain {
		t.Fatalf("plain help must contain no ANSI codes")
	}
	if StripANSI(helpColor) == helpColor {
		t.Fatalf("color help must contain ANSI codes")
	}
	if StripANSI(helpColor) != helpPlain {
		t.Fatalf("stripping ANSI from color help must equal plain help:\n--- stripped ---\n%s\n--- plain ---\n%s", StripANSI(helpColor), helpPlain)
	}
	assertGolden(t, "help_plain.golden", helpPlain)
	assertGolden(t, "help_color.golden", helpColor)

	// 2. Status (running + stopped)
	runningView := StatusView{
		Running:        true,
		PID:            4210,
		Uptime:         "14m 32s",
		Port:           8765,
		Version:        "1.3.0",
		ActiveJobs:     2,
		ActiveAgents:   1,
		WakeLockActive: true,
		Backend:        "termux",
	}
	statusRunPlain := plain.FormatStatus(runningView)
	statusRunColor := color.FormatStatus(runningView)
	if StripANSI(statusRunPlain) != statusRunPlain {
		t.Fatalf("plain status must contain no ANSI codes")
	}
	if StripANSI(statusRunColor) == statusRunColor {
		t.Fatalf("color status must contain ANSI codes")
	}
	for _, line := range strings.Split(strings.TrimRight(statusRunColor, "\n"), "\n") {
		if w := VisibleWidth(line); w > 40 {
			t.Fatalf("color status line exceeds 40 columns (%d): %q", w, StripANSI(line))
		}
	}
	assertGolden(t, "status_running_plain.golden", statusRunPlain)
	assertGolden(t, "status_running_color.golden", statusRunColor)

	stoppedView := StatusView{
		Running:         false,
		Port:            8765,
		Version:         "1.3.0",
		LatestVersion:   "1.4.0",
		UpdateAvailable: true,
		Backend:         "termux",
	}
	statusStopPlain := plain.FormatStatus(stoppedView)
	statusStopColor := color.FormatStatus(stoppedView)
	for _, line := range strings.Split(strings.TrimRight(statusStopColor, "\n"), "\n") {
		if w := VisibleWidth(line); w > 40 {
			t.Fatalf("color stopped status line exceeds 40 columns (%d): %q", w, StripANSI(line))
		}
	}
	assertGolden(t, "status_stopped_plain.golden", statusStopPlain)
	assertGolden(t, "status_stopped_color.golden", statusStopColor)

	// 3. Doctor
	docItems := []DoctorItem{
		{Kind: DoctorOK, Label: "Environment", Detail: "termux"},
		{Kind: DoctorOK, Label: "PATH", Detail: "~/.local/bin is on PATH"},
		{Kind: DoctorOK, Label: "Access key", Detail: "blrp_1a2b…9f8e7d (mode 0600)"},
		{Kind: DoctorWarn, Label: "Autostart", Detail: "Off", Fix: "Run: blorple autostart on"},
		{Kind: DoctorFail, Label: "Bridge port", Detail: "127.0.0.1:8765 is held by another program", Fix: "Stop the other program or run: blorple start --port 8766"},
	}
	docPlain := plain.FormatDoctor("1.3.0", "termux", docItems, 1)
	docColor := color.FormatDoctor("1.3.0", "termux", docItems, 1)
	if StripANSI(docPlain) != docPlain {
		t.Fatalf("plain doctor must contain no ANSI codes")
	}
	if StripANSI(docColor) == docColor {
		t.Fatalf("color doctor must contain ANSI codes")
	}
	for _, line := range strings.Split(strings.TrimRight(docColor, "\n"), "\n") {
		if w := VisibleWidth(line); w > 40 {
			t.Fatalf("color doctor line exceeds 40 columns (%d): %q", w, StripANSI(line))
		}
	}
	assertGolden(t, "doctor_plain.golden", docPlain)
	assertGolden(t, "doctor_color.golden", docColor)
}

func TestNarrowScreenDropsBordersKeepsSymbols(t *testing.T) {
	narrow := NewRenderer(Options{Level: Color256, Plain: false, Width: 32})
	out := narrow.FormatStatus(StatusView{
		Running: true,
		PID:     123,
		Uptime:  "5s",
		Port:    8765,
		Version: "1.3.0",
	})
	clean := StripANSI(out)
	if strings.Contains(clean, "╭") || strings.Contains(clean, "│") || strings.Contains(clean, "╰") {
		t.Fatalf("narrow (<40 cols) must drop box borders, got:\n%s", clean)
	}
	if !strings.Contains(clean, "✔") {
		t.Fatalf("narrow output must preserve status symbol ✔, got:\n%s", clean)
	}
}

func TestDetectWithEnv_PlainAndASCII(t *testing.T) {
	var buf bytes.Buffer
	// Non-TTY buffer is always plain.
	r := DetectWithEnv(&buf, false, func(k string) string {
		if k == "COLORTERM" {
			return "truecolor"
		}
		return ""
	})
	if !r.Plain || r.Level != ColorNone || r.Animated {
		t.Fatalf("non-TTY writer must default to plain mode: %+v", r)
	}

	// Non-UTF8 locale triggers ASCII mode.
	rASCII := DetectWithEnv(&buf, false, func(k string) string {
		if k == "LANG" {
			return "C"
		}
		return ""
	})
	if !rASCII.ASCII || rASCII.DoneSym() != "[ok]" || rASCII.SpinnerFrames()[0] != "|" {
		t.Fatalf("expected ASCII fallback for LANG=C: %+v", rASCII)
	}

	// BLORPLE_ASCII=1 forces ASCII mode.
	rASCII2 := DetectWithEnv(&buf, false, func(k string) string {
		if k == "BLORPLE_ASCII" {
			return "1"
		}
		return ""
	})
	if !rASCII2.ASCII {
		t.Fatalf("expected ASCII fallback for BLORPLE_ASCII=1")
	}
}

func TestColorFallbackLevels(t *testing.T) {
	tc := NewRenderer(Options{Level: ColorTrueColor})
	c256 := NewRenderer(Options{Level: Color256})
	c16 := NewRenderer(Options{Level: Color16})
	none := NewRenderer(Options{Level: ColorNone, Plain: true})

	if !strings.Contains(tc.Color(ColorBrand, "hi"), "\x1b[38;2;103;80;164m") {
		t.Fatalf("unexpected truecolor sequence: %q", tc.Color(ColorBrand, "hi"))
	}
	if !strings.Contains(c256.Color(ColorBrand, "hi"), "\x1b[38;5;97m") {
		t.Fatalf("unexpected 256-color sequence: %q", c256.Color(ColorBrand, "hi"))
	}
	if !strings.Contains(c16.Color(ColorBrand, "hi"), "\x1b[35m") {
		t.Fatalf("unexpected 16-color sequence: %q", c16.Color(ColorBrand, "hi"))
	}
	if none.Color(ColorBrand, "hi") != "hi" {
		t.Fatalf("plain color must be a no-op")
	}
}

func TestShortenMiddleAndFormatLogLine(t *testing.T) {
	if got := ShortenMiddle("blrp_1a2b11223344556677889f8e7d", 16, false); VisibleWidth(got) > 16 || !strings.Contains(got, "…") {
		t.Fatalf("unexpected ShortenMiddle: %q", got)
	}
	plain := NewRenderer(Options{Plain: true})
	raw := "2026/12/14 11:00:00 [blorple-bridge] error: failed to bind"
	if plain.FormatLogLine(raw) != raw {
		t.Fatalf("plain FormatLogLine must leave line untouched")
	}
	col := NewRenderer(Options{Level: ColorTrueColor})
	styled := col.FormatLogLine(raw)
	if StripANSI(styled) != raw || styled == raw {
		t.Fatalf("color FormatLogLine must preserve text while adding ANSI: %q", styled)
	}
}
