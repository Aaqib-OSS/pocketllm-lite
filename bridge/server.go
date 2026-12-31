package main

import (
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"mime"
	"net/http"
	"os"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
	"sync"
	"time"
)

const bridgeVersion = "1.5.2"

type BridgeServer struct {
	token          string
	workspaceRoot  string
	configDir      string
	backend        string
	hostname       string
	wakeLockActive bool
	allowBroad     bool
	startedAt      time.Time
	sessions       *SessionManager
	jobs           *JobManager
	agents         *AgentManager
	mcp            *McpManager
	mux            *http.ServeMux
	stop           chan struct{}
	stopOnce       sync.Once
}

func NewBridgeServer(
	token, workspaceRoot, backend string,
	wakeLockActive, allowBroad bool,
	maxSessions, maxJobs int,
) *BridgeServer {
	configDir := defaultConfigDir()
	if configDir == "" {
		configDir = filepath.Join(workspaceRoot, ".blorple-bridge-runtime")
	}
	return NewBridgeServerWithConfigDir(token, workspaceRoot, configDir, backend, wakeLockActive, allowBroad, maxSessions, maxJobs)
}

func NewBridgeServerWithConfigDir(
	token, workspaceRoot, configDir, backend string,
	wakeLockActive, allowBroad bool,
	maxSessions, maxJobs int,
) *BridgeServer {
	host, _ := os.Hostname()
	if host == "" {
		host = "local-device"
	}
	if strings.TrimSpace(configDir) == "" {
		configDir = filepath.Join(workspaceRoot, ".blorple-bridge-runtime")
	}
	s := &BridgeServer{
		token:          token,
		workspaceRoot:  workspaceRoot,
		configDir:      configDir,
		backend:        backend,
		hostname:       host,
		wakeLockActive: wakeLockActive,
		allowBroad:     allowBroad,
		startedAt:      time.Now().UTC(),
		sessions:       NewSessionManager(workspaceRoot, maxSessions, allowBroad),
		jobs:           NewJobManagerWithHistory(maxJobs, defaultJobsHistoryFile(configDir)),
		agents:         NewAgentManager(workspaceRoot, configDir, backend, allowBroad, 6),
		mcp:            NewMcpManager(workspaceRoot, configDir),
		mux:            http.NewServeMux(),
		stop:           make(chan struct{}),
	}
	s.registerRoutes()
	go s.agents.watchAbandoned(s.stop)
	return s
}

func (s *BridgeServer) Handler() http.Handler {
	return s.AuthMiddleware(s.mux)
}

func (s *BridgeServer) Close() {
	s.stopOnce.Do(func() { close(s.stop) })
	s.mcp.CloseAll()
	s.agents.CloseAll()
	s.jobs.Shutdown()
	s.sessions.CloseAll()
}

func (s *BridgeServer) registerRoutes() {
	s.mux.HandleFunc("/v1/health", s.handleHealth)
	s.mux.HandleFunc("/v1/sessions", s.handleSessions)
	s.mux.HandleFunc("/v1/sessions/", s.handleSessionByID)
	s.mux.HandleFunc("/v1/agents", s.handleAgents)
	s.mux.HandleFunc("/v1/agents/", s.handleAgentRoutes)
	s.mux.HandleFunc("/v1/mcp", s.handleMcpServers)
	s.mux.HandleFunc("/v1/mcp/", s.handleMcpServer)
	s.mux.HandleFunc("/v1/usage/limits", s.handleUsageLimits)
	s.mux.HandleFunc("/v1/usage/tokens", s.handleUsageTokens)
	s.mux.HandleFunc("/v1/exec", s.handleExec)
	s.mux.HandleFunc("/v1/jobs", s.handleJobs)
	s.mux.HandleFunc("/v1/jobs/", s.handleJobByID)
	s.mux.HandleFunc("/v1/files/write", s.handleFileWrite)
	s.mux.HandleFunc("/v1/files/read", s.handleFileRead)
	s.mux.HandleFunc("/v1/files/list", s.handleFileList)
	s.mux.HandleFunc("/v1/artifacts", s.handleArtifact)
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeError(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}

func (s *BridgeServer) handleHealth(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	procCount := sameUIDProcessCount()
	payload := map[string]any{
		"ok":             true,
		"version":        bridgeVersion,
		"pid":            os.Getpid(),
		"backend":        s.backend,
		"os":             runtime.GOOS,
		"arch":           runtime.GOARCH,
		"hostname":       s.hostname,
		"workspaceRoot":  s.workspaceRoot,
		"wakeLockActive": s.wakeLockActive,
		"allowBroad":     s.allowBroad,
		"agentRelay":     true,
		"capabilities":   []string{"pty", "jobs", "files", "agents", "egress_filter", "usage", "mcp_stdio"},
		"activeSessions": s.sessions.ActiveCount(),
		"activeJobs":     s.jobs.ActiveCount(),
		"activeAgents":   s.agents.ActiveCount(),
		"processCount":   procCount,
		"uptimeSeconds":  int64(time.Since(s.startedAt).Seconds()),
	}
	if procCount >= phantomProcessWarnThreshold {
		payload["processCountWarning"] = fmt.Sprintf(
			"%d processes running under this UID (Android 12+ phantom process limit is %d)",
			procCount,
			phantomProcessLimit,
		)
	}
	writeJSON(w, http.StatusOK, payload)
}

func (s *BridgeServer) handleSessions(w http.ResponseWriter, r *http.Request) {
	switch r.Method {
	case http.MethodGet:
		writeJSON(w, http.StatusOK, map[string]any{
			"sessions": s.sessions.List(),
		})
	case http.MethodPost:
		var req CreateSessionRequest
		if r.Body != nil {
			_ = json.NewDecoder(io.LimitReader(r.Body, 64*1024)).Decode(&req)
		}
		sess, err := s.sessions.Create(req)
		if err != nil {
			status := http.StatusBadRequest
			if err == ErrPathEscape || err == ErrSensitiveCredentialPath {
				status = http.StatusForbidden
			}
			writeError(w, status, err.Error())
			return
		}
		writeJSON(w, http.StatusCreated, sess.Snapshot())
	default:
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
	}
}

func (s *BridgeServer) handleSessionByID(w http.ResponseWriter, r *http.Request) {
	rest := strings.TrimPrefix(r.URL.Path, "/v1/sessions/")
	parts := strings.Split(rest, "/")
	if len(parts) == 0 || parts[0] == "" {
		writeError(w, http.StatusNotFound, "session id required")
		return
	}
	id := parts[0]

	if len(parts) == 1 {
		switch r.Method {
		case http.MethodGet:
			sess, ok := s.sessions.Get(id)
			if !ok {
				writeError(w, http.StatusNotFound, "session not found")
				return
			}
			writeJSON(w, http.StatusOK, sess.Snapshot())
		case http.MethodDelete:
			if err := s.sessions.Delete(id); err != nil {
				writeError(w, http.StatusNotFound, err.Error())
				return
			}
			writeJSON(w, http.StatusOK, map[string]any{"deleted": true, "id": id})
		default:
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		}
		return
	}

	action := parts[1]
	sess, ok := s.sessions.Get(id)
	if !ok {
		writeError(w, http.StatusNotFound, "session not found")
		return
	}

	switch action {
	case "resize":
		if r.Method != http.MethodPost {
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		var body struct {
			Cols int `json:"cols"`
			Rows int `json:"rows"`
		}
		if err := json.NewDecoder(io.LimitReader(r.Body, 4096)).Decode(&body); err != nil {
			writeError(w, http.StatusBadRequest, "invalid json")
			return
		}
		_ = sess.Resize(body.Cols, body.Rows)
		writeJSON(w, http.StatusOK, sess.Snapshot())

	case "ws":
		ws, err := UpgradeWebSocket(w, r)
		if err != nil {
			writeError(w, http.StatusBadRequest, err.Error())
			return
		}
		serveSessionWS(ws, sess)

	default:
		writeError(w, http.StatusNotFound, "unknown session action")
	}
}

func (s *BridgeServer) resolveSessionWorkspace(sessionID, subPath string) (string, *TerminalSession, error) {
	if sessionID != "" {
		if sess, ok := s.sessions.Get(sessionID); ok {
			base := sess.Snapshot().Cwd
			if subPath == "" {
				return base, sess, nil
			}
			resolved, err := ResolveSafePath(base, subPath, s.allowBroad)
			return resolved, sess, err
		}
		// Auto-provision an isolated directory for this session ID even before PTY attach.
		base, err := ResolveSafePath(s.workspaceRoot, filepath.Join("sessions", sessionID), false)
		if err != nil {
			return "", nil, err
		}
		_ = os.MkdirAll(base, 0o755)
		if subPath == "" {
			return base, nil, nil
		}
		resolved, err := ResolveSafePath(base, subPath, s.allowBroad)
		return resolved, nil, err
	}

	if subPath == "" {
		return s.workspaceRoot, nil, nil
	}
	resolved, err := ResolveSafePath(s.workspaceRoot, subPath, s.allowBroad)
	return resolved, nil, err
}

func (s *BridgeServer) handleExec(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	var req ExecRequest
	if err := json.NewDecoder(io.LimitReader(r.Body, 256*1024)).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid json")
		return
	}

	cwd, sess, err := s.resolveSessionWorkspace(req.SessionID, req.Cwd)
	if err != nil {
		status := http.StatusBadRequest
		if err == ErrPathEscape || err == ErrSensitiveCredentialPath {
			status = http.StatusForbidden
		}
		writeError(w, status, err.Error())
		return
	}

	res, err := s.jobs.Execute(req, cwd, sess)
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	writeJSON(w, http.StatusOK, res)
}

func (s *BridgeServer) handleJobs(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"jobs": s.jobs.List(),
	})
}

func (s *BridgeServer) handleJobByID(w http.ResponseWriter, r *http.Request) {
	rest := strings.TrimPrefix(r.URL.Path, "/v1/jobs/")
	parts := strings.Split(rest, "/")
	if len(parts) == 0 || parts[0] == "" {
		writeError(w, http.StatusNotFound, "job id required")
		return
	}
	id := parts[0]

	if len(parts) == 1 {
		if r.Method != http.MethodGet {
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		job, ok := s.jobs.Get(id)
		if !ok {
			writeError(w, http.StatusNotFound, "job not found")
			return
		}
		writeJSON(w, http.StatusOK, job.Snapshot())
		return
	}

	switch parts[1] {
	case "logs":
		if r.Method != http.MethodGet {
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		job, ok := s.jobs.Get(id)
		if !ok {
			writeError(w, http.StatusNotFound, "job not found")
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{
			"id":     id,
			"status": job.Snapshot().Status,
			"logs":   job.Logs(),
		})
	case "stop":
		if r.Method != http.MethodPost {
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		info, err := s.jobs.Stop(id)
		if err != nil {
			writeError(w, http.StatusNotFound, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, info)
	default:
		writeError(w, http.StatusNotFound, "unknown job action")
	}
}

func (s *BridgeServer) handleFileWrite(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	var req struct {
		SessionID string `json:"sessionId,omitempty"`
		Path      string `json:"path"`
		Content   string `json:"content"`
		Encoding  string `json:"encoding,omitempty"` // "utf8" | "base64"
		Append    bool   `json:"append,omitempty"`
	}
	if err := json.NewDecoder(io.LimitReader(r.Body, 4*1024*1024)).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid json")
		return
	}
	target, _, err := s.resolveSessionWorkspace(req.SessionID, req.Path)
	if err != nil {
		status := http.StatusBadRequest
		if err == ErrPathEscape || err == ErrSensitiveCredentialPath {
			status = http.StatusForbidden
		}
		writeError(w, status, err.Error())
		return
	}

	var data []byte
	if strings.EqualFold(req.Encoding, "base64") {
		data, err = base64.StdEncoding.DecodeString(req.Content)
		if err != nil {
			writeError(w, http.StatusBadRequest, "invalid base64 content")
			return
		}
	} else {
		data = []byte(req.Content)
	}

	if err := os.MkdirAll(filepath.Dir(target), 0o755); err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	flags := os.O_CREATE | os.O_WRONLY
	if req.Append {
		flags |= os.O_APPEND
	} else {
		flags |= os.O_TRUNC
	}
	f, err := os.OpenFile(target, flags, 0o644)
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	n, writeErr := f.Write(data)
	closeErr := f.Close()
	if writeErr != nil {
		writeError(w, http.StatusInternalServerError, writeErr.Error())
		return
	}
	if closeErr != nil {
		writeError(w, http.StatusInternalServerError, closeErr.Error())
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"ok":           true,
		"path":         req.Path,
		"resolvedPath": target,
		"bytesWritten": n,
	})
}

func (s *BridgeServer) handleFileRead(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	var req struct {
		SessionID string `json:"sessionId,omitempty"`
		Path      string `json:"path"`
		StartLine int    `json:"startLine,omitempty"`
		EndLine   int    `json:"endLine,omitempty"`
		MaxBytes  int    `json:"maxBytes,omitempty"`
	}
	if err := json.NewDecoder(io.LimitReader(r.Body, 64*1024)).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid json")
		return
	}
	target, _, err := s.resolveSessionWorkspace(req.SessionID, req.Path)
	if err != nil {
		status := http.StatusBadRequest
		if err == ErrPathEscape || err == ErrSensitiveCredentialPath {
			status = http.StatusForbidden
		}
		writeError(w, status, err.Error())
		return
	}
	f, err := os.Open(target)
	if err != nil {
		status := http.StatusInternalServerError
		if os.IsNotExist(err) {
			status = http.StatusNotFound
		}
		writeError(w, status, err.Error())
		return
	}
	defer f.Close()

	content, totalLines, truncated, err := readBoundedLines(f, req.StartLine, req.EndLine, req.MaxBytes)
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"path":       req.Path,
		"content":    content,
		"totalLines": totalLines,
		"truncated":  truncated,
	})
}

func (s *BridgeServer) handleFileList(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	sessionID := r.URL.Query().Get("sessionId")
	subPath := r.URL.Query().Get("path")
	target, _, err := s.resolveSessionWorkspace(sessionID, subPath)
	if err != nil {
		status := http.StatusBadRequest
		if err == ErrPathEscape || err == ErrSensitiveCredentialPath {
			status = http.StatusForbidden
		}
		writeError(w, status, err.Error())
		return
	}
	entries, err := os.ReadDir(target)
	if err != nil {
		writeError(w, http.StatusNotFound, err.Error())
		return
	}
	type item struct {
		Name  string `json:"name"`
		IsDir bool   `json:"isDir"`
		Size  int64  `json:"size"`
	}
	out := make([]item, 0, len(entries))
	for _, e := range entries {
		info, _ := e.Info()
		var sz int64
		if info != nil {
			sz = info.Size()
		}
		out = append(out, item{
			Name:  e.Name(),
			IsDir: e.IsDir(),
			Size:  sz,
		})
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"path":    subPath,
		"cwd":     target,
		"entries": out,
	})
}

func (s *BridgeServer) handleArtifact(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	sessionID := r.URL.Query().Get("sessionId")
	relPath := r.URL.Query().Get("path")
	target, _, err := s.resolveSessionWorkspace(sessionID, relPath)
	if err != nil {
		status := http.StatusBadRequest
		if err == ErrPathEscape || err == ErrSensitiveCredentialPath {
			status = http.StatusForbidden
		}
		writeError(w, status, err.Error())
		return
	}
	stat, err := os.Stat(target)
	if err != nil {
		writeError(w, http.StatusNotFound, err.Error())
		return
	}
	if stat.IsDir() {
		writeError(w, http.StatusBadRequest, "path is a directory")
		return
	}
	const maxArtifactBytes = 10 * 1024 * 1024
	if stat.Size() > maxArtifactBytes {
		writeError(w, http.StatusRequestEntityTooLarge, "artifact exceeds 10 MB limit")
		return
	}
	data, err := os.ReadFile(target)
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	ext := strings.ToLower(filepath.Ext(target))
	mimeType := mime.TypeByExtension(ext)
	if mimeType == "" {
		mimeType = http.DetectContentType(data)
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"name":     filepath.Base(target),
		"path":     relPath,
		"mimeType": mimeType,
		"size":     len(data),
		"base64":   base64.StdEncoding.EncodeToString(data),
	})
}

func (s *BridgeServer) handleAgents(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"bridgeVersion": bridgeVersion,
		"arch":          runtime.GOARCH,
		"backend":       s.backend,
		"agents":        s.agents.ListAgents(),
	})
}

// handleUsageLimits returns how much of each agent's plan is left.
func (s *BridgeServer) handleUsageLimits(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	writeJSON(w, http.StatusOK, s.agents.UsageLimits(r.URL.Query().Get("refresh") == "1"))
}

// handleUsageTokens returns the last 30 days of token counts by model and day.
func (s *BridgeServer) handleUsageTokens(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	offset, _ := strconv.Atoi(r.URL.Query().Get("utcOffsetMinutes"))
	if offset < -24*60 || offset > 24*60 {
		offset = 0
	}
	writeJSON(w, http.StatusOK, s.agents.UsageTokens(time.Duration(offset)*time.Minute))
}

func (s *BridgeServer) handleAgentRoutes(w http.ResponseWriter, r *http.Request) {
	rest := strings.TrimPrefix(r.URL.Path, "/v1/agents/")
	parts := strings.Split(strings.Trim(rest, "/"), "/")
	if len(parts) == 0 || parts[0] == "" {
		writeError(w, http.StatusNotFound, "agent route required")
		return
	}

	// Routes under /v1/agents/sessions/...
	if parts[0] == "sessions" {
		if len(parts) == 1 {
			if r.Method != http.MethodGet {
				writeError(w, http.StatusMethodNotAllowed, "method not allowed")
				return
			}
			writeJSON(w, http.StatusOK, map[string]any{
				"sessions": s.agents.ListSessions(),
			})
			return
		}
		sid := parts[1]
		if len(parts) == 2 {
			switch r.Method {
			case http.MethodGet:
				sess, ok := s.agents.Get(sid)
				if !ok {
					writeError(w, http.StatusNotFound, "agent session not found")
					return
				}
				writeJSON(w, http.StatusOK, sess.Snapshot())
			case http.MethodDelete:
				if err := s.agents.Delete(sid); err != nil {
					writeError(w, http.StatusNotFound, err.Error())
					return
				}
				writeJSON(w, http.StatusOK, map[string]any{"deleted": true, "id": sid})
			default:
				writeError(w, http.StatusMethodNotAllowed, "method not allowed")
			}
			return
		}

		sess, ok := s.agents.Get(sid)
		if !ok {
			writeError(w, http.StatusNotFound, "agent session not found")
			return
		}
		switch parts[2] {
		case "ws":
			var after uint64
			if rawAfter := strings.TrimSpace(r.URL.Query().Get("after")); rawAfter != "" {
				if parsed, err := strconv.ParseUint(rawAfter, 10, 64); err == nil {
					after = parsed
				}
			}
			ws, err := UpgradeWebSocket(w, r)
			if err != nil {
				writeError(w, http.StatusBadRequest, err.Error())
				return
			}
			serveAgentSessionWS(ws, sess, after)
		case "mode":
			if r.Method != http.MethodPost {
				writeError(w, http.StatusMethodNotAllowed, "method not allowed")
				return
			}
			var body struct {
				PermissionMode string `json:"permissionMode"`
			}
			if err := json.NewDecoder(io.LimitReader(r.Body, 4096)).Decode(&body); err != nil {
				writeError(w, http.StatusBadRequest, "invalid json")
				return
			}
			if err := sess.SetPermissionMode(body.PermissionMode); err != nil {
				writeError(w, http.StatusInternalServerError, err.Error())
				return
			}
			writeJSON(w, http.StatusOK, sess.Snapshot())
		default:
			writeError(w, http.StatusNotFound, "unknown agent session action")
		}
		return
	}

	// Route: POST /v1/agents/{id}/path (register or clear custom install path)
	agentID := parts[0]
	if len(parts) == 2 && parts[1] == "path" {
		if r.Method != http.MethodPost {
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		var body struct {
			Path string `json:"path"`
		}
		if err := json.NewDecoder(io.LimitReader(r.Body, 8192)).Decode(&body); err != nil {
			writeError(w, http.StatusBadRequest, "invalid json")
			return
		}
		desc, err := s.agents.SetCustomPath(agentID, body.Path)
		if err != nil {
			status := http.StatusBadRequest
			if err == ErrSensitiveCredentialPath || strings.Contains(err.Error(), "not in the bridge allow-list") {
				status = http.StatusForbidden
			}
			writeError(w, status, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, desc)
		return
	}

	// Route: DELETE /v1/agents/{id}/install (stop sessions, remove custom path / standalone binary)
	if len(parts) == 2 && parts[1] == "install" {
		if r.Method != http.MethodDelete {
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		desc, err := s.agents.UninstallAgent(agentID)
		if err != nil {
			status := http.StatusBadRequest
			if err == ErrSensitiveCredentialPath || strings.Contains(err.Error(), "not in the bridge allow-list") {
				status = http.StatusForbidden
			}
			writeError(w, status, err.Error())
			return
		}
		writeJSON(w, http.StatusOK, desc)
		return
	}

	// Route: POST /v1/agents/{id}/sessions
	if len(parts) == 2 && parts[1] == "sessions" {
		if r.Method != http.MethodPost {
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		var req StartAgentSessionRequest
		if r.Body != nil {
			_ = json.NewDecoder(io.LimitReader(r.Body, 64*1024)).Decode(&req)
		}
		sess, err := s.agents.StartSession(agentID, req)
		if err != nil {
			status := http.StatusBadRequest
			if err == ErrPathEscape || err == ErrSensitiveCredentialPath {
				status = http.StatusForbidden
			} else if strings.Contains(err.Error(), "not in the bridge allow-list") {
				status = http.StatusForbidden
			}
			writeError(w, status, err.Error())
			return
		}
		writeJSON(w, http.StatusCreated, sess.Snapshot())
		return
	}

	writeError(w, http.StatusNotFound, "unknown agent route")
}
