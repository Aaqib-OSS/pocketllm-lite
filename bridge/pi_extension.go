package main

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"os"
	"path/filepath"
)

// blorplePermissionGateExtensionTS is a deterministic pi extension installed
// and SHA-256 verified by the bridge before any `pi --mode rpc` session starts.
//
// pi does not ask before running tools by default. This extension intercepts
// every `tool_call` event and routes confirmations through `ctx.ui.confirm`,
// which pi forwards over RPC as `extension_ui_request`. If the user denies,
// cancels, times out, or UI is unavailable, the tool call is blocked.
const blorplePermissionGateExtensionTS = `// Blorple Permission Gate for pi (--mode rpc)
// Managed and SHA-256 verified by blorple-bridge. Do not edit manually.
import * as fs from "node:fs";

const CREDENTIAL_PATTERNS = [
  /(^|[\s/"'=:;])\.(codex|claude|gemini|pi|ssh)($|[\s/"'=:;])/i,
  /(^|[\s/"'=:;])\.config\/blorple-bridge($|[\s/"'=:;])/i,
  /blorple-bridge[\/\\]token($|[\s"'=:;])/i,
];

const UNSAFE_SHELL_OPS = /(\||>|<<?|;|&&|&|\$\(|\x60|\r|\n|\x00)/;
const FIND_MUTATING = /(^|\s)-(delete|exec|execdir|ok|okdir|fprint0?|fprintf|fls)(\s|$)/i;
const OUTSIDE_PATH = /(^|\s)["']?((~|\$HOME|\$\{HOME\}|\$PREFIX|\$\{PREFIX\})(\/|\s|["']|$)|\.\.(\/|$|\s|["'])|\/(?!dev\/null(\s|["']|$)))/;
const READ_ONLY_PREFIX = /^\s*(ls|ll|pwd|whoami|id|uname|cat|head|tail|wc|grep|rg|find|stat|file|du|df|free|ps|which|echo|date|git\s+(status|log|diff|branch|show))\b/i;

function readMode(): string {
  const modeFile = process.env.BLORPLE_PERMISSION_MODE_FILE;
  if (modeFile) {
    try {
      const raw = fs.readFileSync(modeFile, "utf8").trim();
      if (raw && raw !== "bypassAll") return raw;
    } catch {
      // fall back to env var
    }
  }
  const envMode = (process.env.BLORPLE_PERMISSION_MODE || "manual").trim();
  // Never allow bypassAll for cloud agents.
  if (envMode === "bypassAll" || !envMode) return "manual";
  return envMode;
}

function referencesCredentialPath(text: string): boolean {
  if (!text) return false;
  const norm = text.replace(/\\/g, "/").replace(/\/+/g, "/").replace(/["']/g, "");
  return CREDENTIAL_PATTERNS.some((re) => re.test(norm));
}

function isSafeReadOnlyShell(cmd: string): boolean {
  const trimmed = (cmd || "").trim();
  if (!trimmed) return false;
  if (UNSAFE_SHELL_OPS.test(trimmed)) return false;
  if (referencesCredentialPath(trimmed)) return false;
  if (OUTSIDE_PATH.test(trimmed)) return false;
  if (!READ_ONLY_PREFIX.test(trimmed)) return false;
  if (/^\s*find\b/i.test(trimmed) && FIND_MUTATING.test(trimmed)) return false;
  return true;
}

export default function blorplePermissionGate(pi: any) {
  pi.on("tool_call", async (event: any, ctx: any) => {
    const toolName = String(event?.toolName || event?.name || "tool");
    const input = event?.input || event?.arguments || {};
    const serialized = JSON.stringify(input || {});

    // Hard-block CLI credential and bridge token paths in every mode.
    if (referencesCredentialPath(serialized)) {
      return {
        block: true,
        reason: "Blocked by Blorple: access to CLI credentials or bridge tokens is forbidden.",
      };
    }

    const mode = readMode();
    const lowerTool = toolName.toLowerCase();
    const isReadTool = lowerTool === "read" || lowerTool === "grep" || lowerTool === "find" || lowerTool === "ls";
    const isEditTool = lowerTool === "edit" || lowerTool === "write" || lowerTool === "hashline_edit";
    const isBashTool = lowerTool === "bash" || lowerTool === "shell" || lowerTool === "execute";

    if (mode === "plan") {
      if (isReadTool) {
        const p = String(input.path || input.file_path || "");
        if (p && (p.startsWith("/") || p.startsWith("~") || p.includes(".."))) {
          return { block: true, reason: "Plan mode blocks reading paths outside the workspace." };
        }
        return undefined;
      }
      if (isBashTool && isSafeReadOnlyShell(String(input.command || ""))) {
        return undefined;
      }
      return {
        block: true,
        reason: "Plan mode is read-only. Switch to Manual, Accept edits, or Build to run mutating tools.",
      };
    }

    if (mode === "acceptEdits" && isEditTool) {
      const p = String(input.path || input.file_path || "");
      if (!p.startsWith("/") && !p.startsWith("~") && !p.includes("..")) {
        return undefined;
      }
    }

    if (mode === "build") {
      if (isReadTool) return undefined;
      if (isEditTool) {
        const p = String(input.path || input.file_path || "");
        if (!p.startsWith("/") && !p.startsWith("~") && !p.includes("..")) {
          return undefined;
        }
      }
    }

    // Default (manual) and any non-auto-allowed tool MUST request explicit UI confirmation.
    if (!ctx?.hasUI || typeof ctx?.ui?.confirm !== "function") {
      return {
        block: true,
        reason: "Blocked by Blorple: approval UI unavailable; refusing to run tool without confirmation.",
      };
    }

    const detail = isBashTool
      ? String(input.command || serialized)
      : (input.path || input.file_path ? String(input.path || input.file_path) : serialized);
    const title = isBashTool ? "Run shell command?" : "Allow " + toolName + "?";
    const message = detail.length > 600 ? detail.slice(0, 600) + "..." : detail;

    try {
      const approved = await ctx.ui.confirm(title, message);
      if (approved !== true) {
        return {
          block: true,
          reason: "Denied by user in Blorple.",
        };
      }
      return undefined;
    } catch {
      return {
        block: true,
        reason: "Denied: confirmation failed or timed out.",
      };
    }
  });
}
`

func piPermissionExtensionExpectedSHA() string {
	sum := sha256.Sum256([]byte(blorplePermissionGateExtensionTS))
	return hex.EncodeToString(sum[:])
}

// ensurePiPermissionExtension writes and verifies the Blorple permission gate
// extension for pi. If writing or verifying fails, callers MUST refuse to
// launch pi rather than running it without permission gating.
func ensurePiPermissionExtension(configDir string) (string, error) {
	if configDir == "" {
		return "", errors.New("pi permission extension directory is empty")
	}
	extDir := filepath.Join(configDir, "extensions")
	if err := os.MkdirAll(extDir, 0o700); err != nil {
		return "", fmt.Errorf("create pi extension dir: %w", err)
	}
	extPath := filepath.Join(extDir, "blorple-permission-gate.ts")
	if err := os.WriteFile(extPath, []byte(blorplePermissionGateExtensionTS), 0o644); err != nil {
		return "", fmt.Errorf("write pi permission extension: %w", err)
	}
	readBack, err := os.ReadFile(extPath)
	if err != nil {
		return "", fmt.Errorf("verify pi permission extension: %w", err)
	}
	actual := sha256.Sum256(readBack)
	if hex.EncodeToString(actual[:]) != piPermissionExtensionExpectedSHA() {
		return "", errors.New("pi permission extension integrity check failed")
	}
	return extPath, nil
}
