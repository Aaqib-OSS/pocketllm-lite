package main

import (
	"crypto/subtle"
	"errors"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"strings"
)

var (
	ErrPathEscape              = errors.New("path escapes workspace boundary")
	ErrSensitiveCredentialPath = errors.New("access to credential path is forbidden")
	ErrUnauthorized            = errors.New("unauthorized")
)

// IsSensitiveCredentialPath reports whether path targets a protected CLI
// credential directory (~/.codex, ~/.claude, ~/.gemini, ~/.qwen, ~/.pi, ~/.ssh,
// ~/.local/share/opencode, or ~/.config/blorple-bridge) anywhere in its
// normalized segment list.
func IsSensitiveCredentialPath(path string) bool {
	if strings.TrimSpace(path) == "" {
		return false
	}
	cleaned := filepath.ToSlash(filepath.Clean(path))
	lower := strings.ToLower(cleaned)
	segments := strings.Split(lower, "/")
	for i, seg := range segments {
		switch seg {
		case ".codex", ".claude", ".gemini", ".qwen", ".pi", ".ssh":
			return true
		case ".config":
			if i+1 < len(segments) && segments[i+1] == "blorple-bridge" {
				return true
			}
		case ".local":
			if i+2 < len(segments) && segments[i+1] == "share" && segments[i+2] == "opencode" {
				return true
			}
		}
	}
	return false
}

// AuthMiddleware enforces Bearer authentication and strict loopback Host/Origin
// checks to prevent DNS rebinding and cross-origin attacks.
func (s *BridgeServer) AuthMiddleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if !isLoopbackHostHeader(r.Host) {
			http.Error(w, "forbidden host header", http.StatusForbidden)
			return
		}
		if origin := strings.TrimSpace(r.Header.Get("Origin")); origin != "" {
			if !isAllowedOrigin(origin) {
				http.Error(w, "forbidden origin", http.StatusForbidden)
				return
			}
		}

		token := extractBearerToken(r)
		if !constantTimeEqual(token, s.token) {
			w.Header().Set("WWW-Authenticate", `Bearer realm="blorple-bridge"`)
			http.Error(w, "unauthorized", http.StatusUnauthorized)
			return
		}

		next.ServeHTTP(w, r)
	})
}

func extractBearerToken(r *http.Request) string {
	auth := strings.TrimSpace(r.Header.Get("Authorization"))
	if len(auth) > 7 && strings.EqualFold(auth[:7], "Bearer ") {
		return strings.TrimSpace(auth[7:])
	}
	// WebSocket clients on some platforms pass token via query param.
	if strings.EqualFold(r.Header.Get("Upgrade"), "websocket") {
		return strings.TrimSpace(r.URL.Query().Get("token"))
	}
	return ""
}

func constantTimeEqual(a, b string) bool {
	if len(a) == 0 || len(b) == 0 || len(a) != len(b) {
		return false
	}
	return subtle.ConstantTimeCompare([]byte(a), []byte(b)) == 1
}

func isLoopbackHostHeader(hostHeader string) bool {
	h := strings.TrimSpace(hostHeader)
	if h == "" {
		return false
	}
	host := h
	if parsedHost, _, err := net.SplitHostPort(h); err == nil {
		host = parsedHost
	}
	return host == "127.0.0.1"
}

func isAllowedOrigin(origin string) bool {
	lower := strings.ToLower(strings.TrimSpace(origin))
	// Reject web browser origins completely unless strictly loopback IPv4.
	return strings.HasPrefix(lower, "http://127.0.0.1:") || lower == "http://127.0.0.1"
}

const maxSymlinkDepth = 40

func splitRootAndComponents(absPath string) (string, []string) {
	cleaned := filepath.Clean(strings.TrimPrefix(absPath, `\\?\`))
	vol := filepath.VolumeName(cleaned)
	rest := cleaned[len(vol):]
	root := vol + string(filepath.Separator)
	trimmed := strings.TrimLeft(filepath.ToSlash(rest), "/")
	if trimmed == "" {
		return root, nil
	}
	return root, strings.Split(trimmed, "/")
}

// resolvePathWithDangling resolves symlinks component-by-component, including
// dangling symlinks whose final or intermediate targets do not yet exist, so
// credential and workspace containment checks cannot be bypassed by creating
// a file through a dangling symlink.
func resolvePathWithDangling(path string) (string, error) {
	absPath, err := filepath.Abs(path)
	if err != nil {
		return "", err
	}
	current, remaining := splitRootAndComponents(absPath)
	hops := 0

	for len(remaining) > 0 {
		comp := remaining[0]
		remaining = remaining[1:]
		if comp == "" || comp == "." {
			continue
		}
		if comp == ".." {
			current = filepath.Dir(current)
			continue
		}

		next := filepath.Join(current, comp)
		fi, lstatErr := os.Lstat(next)
		if lstatErr == nil && fi.Mode()&os.ModeSymlink != 0 {
			hops++
			if hops > maxSymlinkDepth {
				return "", errors.New("too many symbolic links")
			}
			target, readErr := os.Readlink(next)
			if readErr != nil {
				return "", readErr
			}
			target = strings.TrimPrefix(target, `\\?\`)
			if IsSensitiveCredentialPath(target) {
				return "", ErrSensitiveCredentialPath
			}
			if filepath.IsAbs(target) {
				newRoot, targetParts := splitRootAndComponents(target)
				current = newRoot
				remaining = append(targetParts, remaining...)
			} else {
				targetParts := strings.Split(filepath.ToSlash(target), "/")
				remaining = append(targetParts, remaining...)
			}
			continue
		}
		if lstatErr == nil || errors.Is(lstatErr, os.ErrNotExist) {
			current = next
			continue
		}
		return "", lstatErr
	}

	resolved := filepath.Clean(current)
	if IsSensitiveCredentialPath(resolved) {
		return "", ErrSensitiveCredentialPath
	}
	return resolved, nil
}

// ResolveSafePath canonicalizes relPath against workspaceRoot and blocks any
// parent traversal or symlink escape outside workspaceRoot unless allowBroad is true.
func ResolveSafePath(workspaceRoot, relPath string, allowBroad bool) (string, error) {
	if strings.TrimSpace(relPath) == "" {
		return "", errors.New("empty path")
	}
	if strings.ContainsRune(relPath, '\x00') {
		return "", errors.New("invalid null byte in path")
	}

	absRoot, err := filepath.Abs(workspaceRoot)
	if err != nil {
		return "", err
	}
	if err := os.MkdirAll(absRoot, 0o755); err != nil {
		return "", err
	}
	realRoot, err := filepath.EvalSymlinks(absRoot)
	if err != nil {
		realRoot = absRoot
	}

	if IsSensitiveCredentialPath(relPath) {
		return "", ErrSensitiveCredentialPath
	}

	var candidate string
	if filepath.IsAbs(relPath) {
		if !allowBroad {
			return "", ErrPathEscape
		}
		candidate = filepath.Clean(relPath)
	} else {
		candidate = filepath.Clean(filepath.Join(realRoot, relPath))
	}

	if IsSensitiveCredentialPath(candidate) {
		return "", ErrSensitiveCredentialPath
	}

	if !allowBroad && !isWithinBase(realRoot, candidate) {
		return "", ErrPathEscape
	}

	resolved, err := resolvePathWithDangling(candidate)
	if err != nil {
		return "", err
	}
	if IsSensitiveCredentialPath(resolved) {
		return "", ErrSensitiveCredentialPath
	}
	if !allowBroad && !isWithinBase(realRoot, resolved) {
		return "", ErrPathEscape
	}
	return resolved, nil
}

func isWithinBase(base, target string) bool {
	rel, err := filepath.Rel(base, target)
	if err != nil {
		return false
	}
	if rel == "." {
		return true
	}
	if rel == ".." || strings.HasPrefix(rel, ".."+string(filepath.Separator)) {
		return false
	}
	return !filepath.IsAbs(rel)
}
