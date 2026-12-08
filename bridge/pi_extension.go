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
import * as path from "node:path";

const PROTECTED_DOT_DIRS = [".codex", ".claude", ".gemini", ".qwen", ".pi", ".ssh"];
const CREDENTIAL_PATTERNS = [
  /(^|[\s/"'=:;])\.(codex|claude|gemini|qwen|pi|ssh)($|[\s/"'=:;])/i,
  /(^|[\s/"'=:;])\.local\/share\/opencode($|[\s/"'=:;])/i,
  /(^|[\s/"'=:;])\.config\/blorple-bridge($|[\s/"'=:;])/i,
  /blorple-bridge[\/\\]token($|[\s"'=:;])/i,
];

const UNSAFE_SHELL_OPS = /(\||>|<<?|;|&&|&|\$\(|\x60|\r|\n|\x00)/;
const FIND_MUTATING = /(^|\s)-(delete|exec|execdir|ok|okdir|fprint0?|fprintf|fls)(\s|$)/i;
const OUTSIDE_PATH = /(^|[\s=])["']?((~|\$HOME|\$\{HOME\}|\$PREFIX|\$\{PREFIX\})(\/|\s|["']|$)|\/(?!dev\/null(\s|["']|$)))/;
const PARENT_TRAVERSAL_SEGMENT = /(^|[\s/"'=:;])\.\.($|[\s/"'=:;])/;
const READ_ONLY_PREFIX = /^\s*(ls|ll|pwd|whoami|id|uname|cat|head|tail|wc|grep|rg|find|stat|file|du|df|free|ps|which|echo|date|git\s+(status|log|diff|branch|show))\b/i;
const MAX_SYMLINK_DEPTH = 40;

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

function normalizeExtglob(s: string): string {
  return s.includes("(") ? s.replace(/[@+*?!]\([^)]*\)/g, "*") : s;
}

function expandBraces(token: string, depth = 0): string[] {
  if (depth >= 3 || !token.includes("{")) return [token];
  let openIdx = -1;
  for (let i = 0; i < token.length; i++) {
    if (token[i] === "{" && (i === 0 || token[i - 1] !== "$")) {
      openIdx = i;
      break;
    }
  }
  if (openIdx < 0) return [token];
  let level = 0;
  let closeIdx = -1;
  for (let i = openIdx; i < token.length; i++) {
    if (token[i] === "{") level++;
    else if (token[i] === "}") {
      level--;
      if (level === 0) {
        closeIdx = i;
        break;
      }
    }
  }
  if (closeIdx < 0) return [token];
  const inner = token.slice(openIdx + 1, closeIdx);
  const options: string[] = [];
  let start = 0;
  level = 0;
  for (let i = 0; i < inner.length; i++) {
    if (inner[i] === "{") level++;
    else if (inner[i] === "}") level--;
    else if (inner[i] === "," && level === 0) {
      options.push(inner.slice(start, i));
      start = i + 1;
    }
  }
  options.push(inner.slice(start));
  if (options.length < 2) return [token];
  const prefix = token.slice(0, openIdx);
  const suffix = token.slice(closeIdx + 1);
  const out: string[] = [];
  for (const opt of options) {
    for (const next of expandBraces(prefix + opt + suffix, depth + 1)) {
      out.push(next);
      if (out.length >= 64) return out;
    }
  }
  return out;
}

function charMatchesClass(cls: string, ch: string): boolean {
  let negated = false;
  let i = 0;
  if (cls.length > 0 && (cls[0] === "!" || cls[0] === "^")) {
    negated = true;
    i = 1;
  }
  const code = ch.charCodeAt(0);
  let matched = false;
  while (i < cls.length) {
    if (i + 2 < cls.length && cls[i + 1] === "-") {
      if (code >= cls.charCodeAt(i) && code <= cls.charCodeAt(i + 2)) {
        matched = true;
        break;
      }
      i += 3;
    } else {
      if (cls.charCodeAt(i) === code) {
        matched = true;
        break;
      }
      i++;
    }
  }
  return negated ? !matched : matched;
}

function globMatches(rawPattern: string, target: string): boolean {
  const pattern = normalizeExtglob(rawPattern);
  if (pattern === target) return true;
  const pLen = pattern.length;
  const tLen = target.length;
  const memo = new Int8Array((pLen + 1) * (tLen + 1));

  function match(pi: number, ti: number): boolean {
    const key = pi * (tLen + 1) + ti;
    if (memo[key] !== 0) return memo[key] === 1;
    let ok = false;
    if (pi === pLen) {
      ok = ti === tLen;
    } else {
      const ch = pattern[pi];
      if (ch === "*") {
        ok = match(pi + 1, ti) || (ti < tLen && match(pi, ti + 1));
      } else if (ch === "?") {
        ok = ti < tLen && match(pi + 1, ti + 1);
      } else if (ch === "[") {
        let close = pi + 1;
        if (close < pLen && (pattern[close] === "!" || pattern[close] === "^")) close++;
        if (close < pLen && pattern[close] === "]") close++;
        while (close < pLen && pattern[close] !== "]") close++;
        if (close < pLen && close > pi + 1 && ti < tLen) {
          if (charMatchesClass(pattern.slice(pi + 1, close), target[ti])) {
            ok = match(close + 1, ti + 1);
          }
        } else {
          ok = ti < tLen && target[ti] === "[" && match(pi + 1, ti + 1);
        }
      } else {
        ok = ti < tLen && ch === target[ti] && match(pi + 1, ti + 1);
      }
    }
    memo[key] = ok ? 1 : -1;
    return ok;
  }

  return match(0, 0);
}

function dotDirGlobMatches(pattern: string, target: string): boolean {
  if (pattern === target) return true;
  const norm = normalizeExtglob(pattern);
  if (!/[*?\[]/.test(norm)) return norm === target;
  if (norm.startsWith(".")) return globMatches(norm, target);
  if (norm.startsWith("[")) {
    const close = norm.indexOf("]", 1);
    if (close > 1) {
      const cls = norm.slice(1, close);
      if (!cls.startsWith("!") && !cls.startsWith("^") && cls.includes(".")) {
        return globMatches(norm, target);
      }
    }
  }
  return false;
}

function referencesExactCredentialPath(text: string): boolean {
  if (!text) return false;
  const slashNorm = text.replace(/\\/g, "/").replace(/\/+/g, "/").replace(/["']/g, "");
  const escNorm = text.replace(/\\(.)/g, "$1").replace(/\/+/g, "/").replace(/["']/g, "");
  return CREDENTIAL_PATTERNS.some((re) => re.test(slashNorm) || re.test(escNorm));
}

function referencesCredentialPath(text: string): boolean {
  if (!text) return false;
  if (referencesExactCredentialPath(text)) {
    return true;
  }

  const extNorm = normalizeExtglob(text);
  const rawTokens = extNorm.split(/[\s;|&<>()]+/);
  for (const rawToken of rawTokens) {
    if (!rawToken) continue;
    const eqIdx = rawToken.indexOf("=");
    const variants = eqIdx >= 0 && eqIdx + 1 < rawToken.length
      ? [rawToken, rawToken.slice(eqIdx + 1)]
      : [rawToken];
    for (const token of variants) {
      const fullyQuoted = token.length >= 2 &&
        ((token.startsWith('"') && token.endsWith('"')) ||
          (token.startsWith("'") && token.endsWith("'")));
      const unquoted = token
        .replace(/\\(.)/g, "$1")
        .replace(/\\/g, "/")
        .replace(/["']/g, "")
        .replace(/\/+/g, "/");
      if (!unquoted) continue;
      for (const expanded of expandBraces(unquoted)) {
        const lower = expanded.toLowerCase();
        const standaloneQuoted = fullyQuoted && !lower.includes("/");
        const segs = lower
          .split("/")
          .map((s) => s.replace(/[:;]+$/, ""))
          .filter(Boolean);
        for (let i = 0; i < segs.length; i++) {
          const seg = segs[i];
          if (standaloneQuoted && seg === ".*") continue;
          if (PROTECTED_DOT_DIRS.some((d) => dotDirGlobMatches(seg, d))) {
            return true;
          }
          if (i + 1 < segs.length && dotDirGlobMatches(seg, ".config")) {
            const next = segs[i + 1];
            if (next !== "*" && globMatches(next, "blorple-bridge")) return true;
            if (i + 2 < segs.length && globMatches(next, "blorple-bridge") && globMatches(segs[i + 2], "token")) {
              return true;
            }
          }
          if (i + 1 < segs.length && seg !== "*" && globMatches(seg, "blorple-bridge") && globMatches(segs[i + 1], "token")) {
            return true;
          }
        }
      }
    }
  }
  return false;
}

function hasParentTraversalSegment(cmd: string): boolean {
  const slashNorm = cmd.replace(/\\/g, "/").replace(/["']/g, "");
  if (PARENT_TRAVERSAL_SEGMENT.test(slashNorm)) return true;
  const escNorm = cmd.replace(/\\(.)/g, "$1").replace(/["']/g, "");
  return PARENT_TRAVERSAL_SEGMENT.test(escNorm);
}

function isSafeReadOnlyShell(cmd: string): boolean {
  const trimmed = (cmd || "").trim();
  if (!trimmed) return false;
  if (UNSAFE_SHELL_OPS.test(trimmed)) return false;
  if (referencesCredentialPath(trimmed)) return false;
  if (OUTSIDE_PATH.test(trimmed)) return false;
  if (hasParentTraversalSegment(trimmed)) return false;
  if (!READ_ONLY_PREFIX.test(trimmed)) return false;
  if (/^\s*find\b/i.test(trimmed) && FIND_MUTATING.test(trimmed)) return false;
  return true;
}

function getWorkspaceRoot(): string {
  const base = (process.env.BLORPLE_WORKSPACE || process.cwd()).trim() || process.cwd();
  try {
    return fs.realpathSync(base);
  } catch {
    return path.resolve(base);
  }
}

function isWithinDir(base: string, target: string): boolean {
  const rel = path.relative(base, target);
  if (!rel || rel === ".") return true;
  return rel !== ".." && !rel.startsWith(".." + path.sep) && !path.isAbsolute(rel);
}

function splitPathComponents(absPath: string): { root: string; parts: string[] } {
  const resolved = path.resolve(absPath);
  const parsed = path.parse(resolved);
  const rest = resolved.slice(parsed.root.length);
  const parts = rest.split(/[\/\\]+/).filter(Boolean);
  return { root: parsed.root, parts };
}

type PathCheckResult = {
  resolved: string | null;
  credential: boolean;
  withinWorkspace: boolean;
};

function resolveAndCheckPath(rawPath: string, workspaceRoot: string): PathCheckResult {
  const trimmed = rawPath.trim();
  if (!trimmed) {
    return { resolved: null, credential: false, withinWorkspace: false };
  }
  if (trimmed.includes("\0")) {
    return { resolved: null, credential: false, withinWorkspace: false };
  }
  if (referencesCredentialPath(trimmed)) {
    return { resolved: null, credential: true, withinWorkspace: false };
  }
  if (/^(~|\$HOME|\$\{HOME\}|\$PREFIX|\$\{PREFIX\})([\/\\]|$)/.test(trimmed)) {
    return { resolved: null, credential: false, withinWorkspace: false };
  }

  const candidate = path.isAbsolute(trimmed)
    ? path.resolve(trimmed)
    : path.resolve(workspaceRoot, trimmed);
  if (referencesCredentialPath(candidate)) {
    return { resolved: null, credential: true, withinWorkspace: false };
  }

  let { root: current, parts: remaining } = splitPathComponents(candidate);
  let hops = 0;

  while (remaining.length > 0) {
    const comp = remaining.shift()!;
    if (!comp || comp === ".") continue;
    if (comp === "..") {
      current = path.dirname(current);
      continue;
    }
    const next = path.join(current, comp);
    try {
      const stat = fs.lstatSync(next);
      if (stat.isSymbolicLink()) {
        hops++;
        if (hops > MAX_SYMLINK_DEPTH) {
          return { resolved: null, credential: false, withinWorkspace: false };
        }
        const target = fs.readlinkSync(next);
        if (referencesCredentialPath(target)) {
          return { resolved: null, credential: true, withinWorkspace: false };
        }
        if (path.isAbsolute(target)) {
          const split = splitPathComponents(target);
          current = split.root;
          remaining = [...split.parts, ...remaining];
        } else {
          const relParts = target.split(/[\/\\]+/).filter(Boolean);
          remaining = [...relParts, ...remaining];
        }
        continue;
      }
      current = next;
    } catch (err: any) {
      if (err && err.code === "ENOENT") {
        current = next;
        continue;
      }
      return { resolved: null, credential: false, withinWorkspace: false };
    }
  }

  const finalPath = path.resolve(current);
  if (referencesCredentialPath(finalPath)) {
    return { resolved: finalPath, credential: true, withinWorkspace: false };
  }
  return {
    resolved: finalPath,
    credential: false,
    withinWorkspace: isWithinDir(workspaceRoot, finalPath),
  };
}

function extractToolPaths(input: any): string[] {
  if (!input || typeof input !== "object") return [];
  const out: string[] = [];
  for (const key of ["path", "file_path", "filePath", "dir", "directory", "cwd", "target"]) {
    const val = input[key];
    if (typeof val === "string" && val.trim()) {
      out.push(val.trim());
    }
  }
  if (Array.isArray(input.paths)) {
    for (const item of input.paths) {
      if (typeof item === "string" && item.trim()) {
        out.push(item.trim());
      }
    }
  }
  return out;
}

export default function blorplePermissionGate(pi: any) {
  pi.on("tool_call", async (event: any, ctx: any) => {
    const toolName = String(event?.toolName || event?.name || "tool");
    const input = event?.input || event?.arguments || {};
    const serialized = JSON.stringify(input || {});

    const mode = readMode();
    const lowerTool = toolName.toLowerCase();
    const isReadTool = lowerTool === "read" || lowerTool === "grep" || lowerTool === "find" || lowerTool === "ls";
    const isEditTool = lowerTool === "edit" || lowerTool === "write" || lowerTool === "hashline_edit";
    const isBashTool = lowerTool === "bash" || lowerTool === "shell" || lowerTool === "execute";

    const workspaceRoot = getWorkspaceRoot();
    const toolPaths = extractToolPaths(input);
    const globArg = typeof input?.glob === "string" ? input.glob.trim() : "";

    // Hard-block CLI credential and bridge token paths in every mode (exact or glob-expanded).
    const credentialBlocked =
      referencesExactCredentialPath(serialized) ||
      (isBashTool && referencesCredentialPath(String(input?.command || ""))) ||
      (globArg !== "" && referencesCredentialPath(globArg)) ||
      toolPaths.some((p) => referencesCredentialPath(p));
    if (credentialBlocked) {
      return {
        block: true,
        reason: "Blocked by Blorple: access to CLI credentials or bridge tokens is forbidden.",
      };
    }

    const pathChecks = toolPaths.map((p) => resolveAndCheckPath(p, workspaceRoot));

    // Also hard-block workspace symlinks (including dangling ones) targeting credentials.
    if (pathChecks.some((c) => c.credential)) {
      return {
        block: true,
        reason: "Blocked by Blorple: access to CLI credentials or bridge tokens is forbidden.",
      };
    }

    const hasExplicitPaths = pathChecks.length > 0;
    const cwdCheck = resolveAndCheckPath(process.cwd(), workspaceRoot);
    const readPathsInWorkspace = hasExplicitPaths
      ? pathChecks.every((c) => c.withinWorkspace)
      : (lowerTool !== "read" && !cwdCheck.credential && cwdCheck.withinWorkspace);
    const editPathsInWorkspace = hasExplicitPaths && pathChecks.every((c) => c.withinWorkspace);

    if (mode === "plan") {
      if (isReadTool) {
        if (!readPathsInWorkspace) {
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
      if (editPathsInWorkspace) {
        return undefined;
      }
    }

    if (mode === "build") {
      if (isReadTool && readPathsInWorkspace) {
        return undefined;
      }
      if (isEditTool && editPathsInWorkspace) {
        return undefined;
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
      : (toolPaths.length > 0 ? toolPaths.join(", ") : serialized);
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
