package ui

import (
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"testing"
)

// The installer and the bridge share one palette.
func TestPaletteMatchesSetupSh(t *testing.T) {
	setupPath := filepath.Join("..", "..", "..", "webapp", "public", "setup.sh")
	data, err := os.ReadFile(setupPath)
	if err != nil {
		t.Fatalf("cannot read setup.sh at %s: %v", setupPath, err)
	}
	re := regexp.MustCompile(`(?m)^PALETTE_([A-Z]+)="(#?[0-9A-Fa-f]{6})"`)
	found := map[string]string{}
	for _, m := range re.FindAllStringSubmatch(string(data), -1) {
		found[m[1]] = strings.ToUpper(m[2])
	}
	for _, tok := range PaletteTokens() {
		got, ok := found[tok.Name]
		if !ok {
			t.Fatalf("setup.sh missing PALETTE_%s hex definition (expected %s)", tok.Name, tok.Hex)
		}
		if got != strings.ToUpper(tok.Hex) {
			t.Fatalf("palette mismatch for %s: setup.sh has %s, Go ui has %s", tok.Name, got, tok.Hex)
		}
	}
}
