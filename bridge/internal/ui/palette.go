package ui

// Palette hex values are shared with webapp/public/setup.sh (verified by test).
// Derived from the Blorple Material 3 purple seed (#6750A4) through pink and blue.
// All foreground tones avoid pure white (#FFFFFF) and pure black (#000000) so
// output remains legible on both dark and light Termux themes.
const (
	HexBrand   = "#6750A4"
	HexPurple  = "#9B7CEB"
	HexPink    = "#D47AB8"
	HexBlue    = "#5E9AF2"
	HexSuccess = "#2FA876"
	HexWarn    = "#D99226"
	HexError   = "#E05263"
	HexMuted   = "#8A8699"
)

// ColorSpec describes one palette token across truecolor, 256-color, and 16-color terminals.
type ColorSpec struct {
	Name    string
	Hex     string
	R, G, B uint8
	ANSI256 int
	ANSI16  int
}

var (
	ColorBrand   = ColorSpec{Name: "BRAND", Hex: HexBrand, R: 0x67, G: 0x50, B: 0xA4, ANSI256: 97, ANSI16: 35}
	ColorPurple  = ColorSpec{Name: "PURPLE", Hex: HexPurple, R: 0x9B, G: 0x7C, B: 0xEB, ANSI256: 141, ANSI16: 35}
	ColorPink    = ColorSpec{Name: "PINK", Hex: HexPink, R: 0xD4, G: 0x7A, B: 0xB8, ANSI256: 175, ANSI16: 35}
	ColorBlue    = ColorSpec{Name: "BLUE", Hex: HexBlue, R: 0x5E, G: 0x9A, B: 0xF2, ANSI256: 75, ANSI16: 34}
	ColorSuccess = ColorSpec{Name: "SUCCESS", Hex: HexSuccess, R: 0x2F, G: 0xA8, B: 0x76, ANSI256: 72, ANSI16: 32}
	ColorWarn    = ColorSpec{Name: "WARN", Hex: HexWarn, R: 0xD9, G: 0x92, B: 0x26, ANSI256: 178, ANSI16: 33}
	ColorError   = ColorSpec{Name: "ERROR", Hex: HexError, R: 0xE0, G: 0x52, B: 0x63, ANSI256: 167, ANSI16: 31}
	ColorMuted   = ColorSpec{Name: "MUTED", Hex: HexMuted, R: 0x8A, G: 0x86, B: 0x99, ANSI256: 103, ANSI16: 90}
)

// PaletteTokens returns all palette tokens in canonical order (used for cross-language sync tests).
func PaletteTokens() []ColorSpec {
	return []ColorSpec{
		ColorBrand,
		ColorPurple,
		ColorPink,
		ColorBlue,
		ColorSuccess,
		ColorWarn,
		ColorError,
		ColorMuted,
	}
}
