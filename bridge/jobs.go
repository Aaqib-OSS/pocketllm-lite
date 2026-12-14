package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"sync"
	"time"
	"unicode/utf8"
)

const (
	maxJobHistoryEntries    = 100
	maxPersistedJobLogBytes = 64 * 1024
)

type JobInfo struct {
	ID         string     `json:"id"`
	Title      string     `json:"title"`
	Command    string     `json:"command"`
	SessionID  string     `json:"sessionId"`
	OwnerType  string     `json:"ownerType"`
	OwnerID    string     `json:"ownerId"`
	Cwd        string     `json:"cwd"`
	Status     string     `json:"status"` // "running" | "completed" | "failed" | "stopped" | "interrupted"
	ExitCode   *int       `json:"exitCode,omitempty"`
	StartedAt  time.Time  `json:"startedAt"`
	FinishedAt *time.Time `json:"finishedAt,omitempty"`
	DurationMs int64      `json:"durationMs"`
}

type persistedJobRecord struct {
	JobInfo
	Logs string `json:"logs,omitempty"`
}

type managedJob struct {
	mu   sync.Mutex
	info JobInfo
	cmd  *exec.Cmd
	logs bytes.Buffer
}

func (j *managedJob) Snapshot() JobInfo {
	j.mu.Lock()
	defer j.mu.Unlock()
	snap := j.info
	if snap.Status == "running" {
		snap.DurationMs = time.Since(snap.StartedAt).Milliseconds()
	}
	return snap
}

func (j *managedJob) WriteLog(p []byte) {
	j.mu.Lock()
	defer j.mu.Unlock()
	// Cap raw log buffer at 2 MiB per job to guard RAM on mobile devices.
	const maxLogBytes = 2 * 1024 * 1024
	if j.logs.Len()+len(p) > maxLogBytes {
		excess := j.logs.Len() + len(p) - maxLogBytes
		if excess >= j.logs.Len() {
			j.logs.Reset()
		} else {
			kept := append([]byte(nil), j.logs.Bytes()[excess:]...)
			j.logs.Reset()
			j.logs.Write(kept)
		}
	}
	j.logs.Write(p)
}

func (j *managedJob) Logs() string {
	j.mu.Lock()
	defer j.mu.Unlock()
	return j.logs.String()
}

type JobManager struct {
	mu          sync.RWMutex
	persistMu   sync.Mutex
	maxRunning  int
	historyPath string
	jobs        map[string]*managedJob
	order       []string
}

func NewJobManager(maxRunning int) *JobManager {
	return NewJobManagerWithHistory(maxRunning, "")
}

func NewJobManagerWithHistory(maxRunning int, historyPath string) *JobManager {
	if maxRunning <= 0 {
		maxRunning = 12
	}
	jm := &JobManager{
		maxRunning:  maxRunning,
		historyPath: strings.TrimSpace(historyPath),
		jobs:        make(map[string]*managedJob),
	}
	if jm.historyPath != "" {
		jm.loadHistory()
	}
	return jm
}

func tailBytesUTF8(s string, maxBytes int) string {
	if maxBytes <= 0 || len(s) <= maxBytes {
		return s
	}
	start := len(s) - maxBytes
	for start < len(s) && !utf8.RuneStart(s[start]) {
		start++
	}
	return s[start:]
}

func (jm *JobManager) loadHistory() {
	f, err := os.Open(jm.historyPath)
	if err != nil {
		return
	}
	defer f.Close()

	jm.mu.Lock()
	defer jm.mu.Unlock()

	reader := bufio.NewReaderSize(f, 64*1024)
	for {
		line, readErr := reader.ReadBytes('\n')
		trimmed := bytes.TrimSpace(line)
		if len(trimmed) > 0 {
			var rec persistedJobRecord
			if json.Unmarshal(trimmed, &rec) == nil && strings.TrimSpace(rec.ID) != "" {
				if rec.Status == "running" {
					rec.Status = "interrupted"
				}
				rec.Logs = tailBytesUTF8(rec.Logs, maxPersistedJobLogBytes)
				job := &managedJob{
					info: rec.JobInfo,
				}
				if rec.Logs != "" {
					job.logs.WriteString(rec.Logs)
				}
				if _, exists := jm.jobs[rec.ID]; !exists {
					jm.order = append(jm.order, rec.ID)
				}
				jm.jobs[rec.ID] = job
			}
		}
		if readErr != nil {
			break
		}
	}

	if len(jm.order) > maxJobHistoryEntries {
		drop := jm.order[:len(jm.order)-maxJobHistoryEntries]
		jm.order = append([]string(nil), jm.order[len(jm.order)-maxJobHistoryEntries:]...)
		for _, id := range drop {
			delete(jm.jobs, id)
		}
	}
}

func (jm *JobManager) persistHistory() {
	if jm.historyPath == "" {
		return
	}

	jm.persistMu.Lock()
	defer jm.persistMu.Unlock()

	jm.mu.RLock()
	order := jm.order
	if len(order) > maxJobHistoryEntries {
		order = order[len(order)-maxJobHistoryEntries:]
	}
	records := make([]persistedJobRecord, 0, len(order))
	for _, id := range order {
		job, ok := jm.jobs[id]
		if !ok {
			continue
		}
		records = append(records, persistedJobRecord{
			JobInfo: job.Snapshot(),
			Logs:    tailBytesUTF8(job.Logs(), maxPersistedJobLogBytes),
		})
	}
	jm.mu.RUnlock()

	var buf bytes.Buffer
	for _, rec := range records {
		encoded, err := json.Marshal(rec)
		if err != nil {
			continue
		}
		buf.Write(encoded)
		buf.WriteByte('\n')
	}

	dir := filepath.Dir(jm.historyPath)
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return
	}
	tmp, err := os.CreateTemp(dir, ".jobs-*.jsonl.tmp")
	if err != nil {
		return
	}
	tmpPath := tmp.Name()
	cleanup := true
	defer func() {
		if cleanup {
			_ = os.Remove(tmpPath)
		}
	}()

	_ = tmp.Chmod(0o600)
	if _, err := tmp.Write(buf.Bytes()); err != nil {
		_ = tmp.Close()
		return
	}
	if err := tmp.Sync(); err != nil {
		_ = tmp.Close()
		return
	}
	if err := tmp.Close(); err != nil {
		return
	}
	if err := os.Rename(tmpPath, jm.historyPath); err != nil {
		return
	}
	cleanup = false
}

type ExecRequest struct {
	Command        string `json:"command"`
	SessionID      string `json:"sessionId,omitempty"`
	Title          string `json:"title,omitempty"`
	OwnerType      string `json:"ownerType,omitempty"`
	OwnerID        string `json:"ownerId,omitempty"`
	Cwd            string `json:"cwd,omitempty"`
	Background     bool   `json:"background,omitempty"`
	TimeoutSeconds int    `json:"timeoutSeconds,omitempty"`
	HeadLines      int    `json:"headLines,omitempty"`
	TailLines      int    `json:"tailLines,omitempty"`
}

type ExecResponse struct {
	JobID      string `json:"jobId"`
	SessionID  string `json:"sessionId"`
	Status     string `json:"status"`
	ExitCode   *int   `json:"exitCode,omitempty"`
	Output     string `json:"output"`
	TotalLines int    `json:"totalLines"`
	Truncated  bool   `json:"truncated"`
	DurationMs int64  `json:"durationMs"`
	Cwd        string `json:"cwd"`
}

func (jm *JobManager) ActiveCount() int {
	jm.mu.RLock()
	defer jm.mu.RUnlock()
	n := 0
	for _, j := range jm.jobs {
		if j.Snapshot().Status == "running" {
			n++
		}
	}
	return n
}

func (jm *JobManager) List() []JobInfo {
	jm.mu.RLock()
	defer jm.mu.RUnlock()
	out := make([]JobInfo, 0, len(jm.order))
	for i := len(jm.order) - 1; i >= 0; i-- {
		if j, ok := jm.jobs[jm.order[i]]; ok {
			out = append(out, j.Snapshot())
		}
	}
	return out
}

func (jm *JobManager) Get(id string) (*managedJob, bool) {
	jm.mu.RLock()
	defer jm.mu.RUnlock()
	j, ok := jm.jobs[id]
	return j, ok
}

func (jm *JobManager) Stop(id string) (JobInfo, error) {
	jm.mu.RLock()
	job, ok := jm.jobs[id]
	jm.mu.RUnlock()
	if !ok {
		return JobInfo{}, errors.New("job not found")
	}

	job.mu.Lock()
	if job.info.Status != "running" {
		snap := job.info
		job.mu.Unlock()
		return snap, nil
	}
	cmd := job.cmd
	job.info.Status = "stopped"
	now := time.Now().UTC()
	job.info.FinishedAt = &now
	job.info.DurationMs = now.Sub(job.info.StartedAt).Milliseconds()
	code := 130
	job.info.ExitCode = &code
	job.logs.WriteString("\n^C [SIGTERM] Stopped by user\n")
	snap := job.info
	job.mu.Unlock()

	killProcessTree(cmd)
	jm.persistHistory()
	return snap, nil
}

func (jm *JobManager) StopAll() {
	jm.mu.RLock()
	ids := make([]string, 0, len(jm.jobs))
	for id := range jm.jobs {
		ids = append(ids, id)
	}
	jm.mu.RUnlock()
	for _, id := range ids {
		_, _ = jm.Stop(id)
	}
}

// Shutdown terminates any still-running jobs during bridge shutdown, marks
// them "interrupted", and flushes job history to disk.
func (jm *JobManager) Shutdown() {
	jm.mu.RLock()
	jobs := make([]*managedJob, 0, len(jm.jobs))
	for _, j := range jm.jobs {
		jobs = append(jobs, j)
	}
	jm.mu.RUnlock()

	now := time.Now().UTC()
	var cmds []*exec.Cmd
	for _, job := range jobs {
		job.mu.Lock()
		if job.info.Status == "running" {
			job.info.Status = "interrupted"
			finished := now
			job.info.FinishedAt = &finished
			job.info.DurationMs = now.Sub(job.info.StartedAt).Milliseconds()
			if job.cmd != nil {
				cmds = append(cmds, job.cmd)
			}
		}
		job.mu.Unlock()
	}
	for _, cmd := range cmds {
		killProcessTree(cmd)
	}
	jm.persistHistory()
}

type sessionEchoWriter struct {
	job     *managedJob
	session *TerminalSession
}

func (w *sessionEchoWriter) Write(p []byte) (int, error) {
	w.job.WriteLog(p)
	if w.session != nil {
		w.session.AppendOutput(p)
	}
	return len(p), nil
}

func (jm *JobManager) Execute(
	req ExecRequest,
	cwd string,
	session *TerminalSession,
) (ExecResponse, error) {
	if strings.TrimSpace(req.Command) == "" {
		return ExecResponse{}, errors.New("command is required")
	}

	if jm.ActiveCount() >= jm.maxRunning {
		return ExecResponse{}, fmt.Errorf("maximum concurrent jobs (%d) reached", jm.maxRunning)
	}

	if err := os.MkdirAll(cwd, 0o755); err != nil {
		return ExecResponse{}, err
	}

	ownerType := req.OwnerType
	if ownerType != "user" {
		ownerType = "agent"
	}
	title := strings.TrimSpace(req.Title)
	if title == "" {
		title = req.Command
		if len(title) > 72 {
			title = title[:69] + "..."
		}
	}

	jobID := "job_" + randomHex(6)
	now := time.Now().UTC()
	job := &managedJob{
		info: JobInfo{
			ID:        jobID,
			Title:     title,
			Command:   req.Command,
			SessionID: req.SessionID,
			OwnerType: ownerType,
			OwnerID:   req.OwnerID,
			Cwd:       cwd,
			Status:    "running",
			StartedAt: now,
		},
	}

	jm.mu.Lock()
	jm.jobs[jobID] = job
	jm.order = append(jm.order, jobID)
	if len(jm.order) > maxJobHistoryEntries {
		oldest := jm.order[0]
		jm.order = jm.order[1:]
		if j, ok := jm.jobs[oldest]; ok && j.Snapshot().Status != "running" {
			delete(jm.jobs, oldest)
		}
	}
	jm.mu.Unlock()

	if session != nil {
		session.AppendOutput([]byte(fmt.Sprintf("\r\n\x1b[36m[%s]\x1b[0m $ %s\r\n", ownerType, req.Command)))
	}

	cmd := buildShellExecCmd(req.Command, cwd)
	cmd.Env = append(os.Environ(),
		"TERM=xterm-256color",
		"BLORPLE_JOB_ID="+jobID,
		"BLORPLE_WORKSPACE="+cwd,
	)

	writer := &sessionEchoWriter{job: job, session: session}
	cmd.Stdout = writer
	cmd.Stderr = writer

	job.mu.Lock()
	job.cmd = cmd
	job.mu.Unlock()

	if err := cmd.Start(); err != nil {
		finishErr := -1
		end := time.Now().UTC()
		job.mu.Lock()
		job.info.Status = "failed"
		job.info.ExitCode = &finishErr
		job.info.FinishedAt = &end
		job.info.DurationMs = end.Sub(job.info.StartedAt).Milliseconds()
		job.logs.WriteString(err.Error() + "\n")
		job.mu.Unlock()
		jm.persistHistory()
		return ExecResponse{}, err
	}
	jm.persistHistory()

	waitAndFinalize := func() int {
		err := cmd.Wait()
		code := 0
		if err != nil {
			if exitErr, ok := err.(*exec.ExitError); ok {
				code = exitErr.ExitCode()
			} else {
				code = -1
			}
		}
		end := time.Now().UTC()
		job.mu.Lock()
		if job.info.Status == "running" {
			if code == 0 {
				job.info.Status = "completed"
			} else {
				job.info.Status = "failed"
			}
			job.info.ExitCode = &code
			job.info.FinishedAt = &end
			job.info.DurationMs = end.Sub(job.info.StartedAt).Milliseconds()
		}
		job.mu.Unlock()
		jm.persistHistory()
		return code
	}

	if req.Background {
		go waitAndFinalize()
		return ExecResponse{
			JobID:      jobID,
			SessionID:  req.SessionID,
			Status:     "running",
			Output:     fmt.Sprintf("Started background job %s: %s", jobID, title),
			TotalLines: 1,
			Truncated:  false,
			DurationMs: 0,
			Cwd:        cwd,
		}, nil
	}

	timeoutSec := req.TimeoutSeconds
	if timeoutSec <= 0 {
		timeoutSec = 30
	}
	if timeoutSec > 300 {
		timeoutSec = 300
	}

	ctx, cancel := context.WithTimeout(context.Background(), time.Duration(timeoutSec)*time.Second)
	defer cancel()

	done := make(chan int, 1)
	go func() {
		done <- waitAndFinalize()
	}()

	var exitCode int
	select {
	case exitCode = <-done:
	case <-ctx.Done():
		_, _ = jm.Stop(jobID)
		exitCode = 124
		job.WriteLog([]byte(fmt.Sprintf("\n[timeout after %ds]\n", timeoutSec)))
		jm.persistHistory()
	}

	raw := job.Logs()
	headLines := req.HeadLines
	if headLines <= 0 {
		headLines = 40
	}
	tailLines := req.TailLines
	if tailLines <= 0 {
		tailLines = 40
	}
	bounded, totalLines, truncated := boundOutputForLLM(raw, headLines, tailLines, 12000)
	snap := job.Snapshot()
	return ExecResponse{
		JobID:      jobID,
		SessionID:  req.SessionID,
		Status:     snap.Status,
		ExitCode:   &exitCode,
		Output:     bounded,
		TotalLines: totalLines,
		Truncated:  truncated,
		DurationMs: snap.DurationMs,
		Cwd:        cwd,
	}, nil
}

// boundOutputForLLM protects small local LLM context windows by capping
// output to leading + trailing lines and a byte budget while preserving raw
// output in the terminal & background task log.
func boundOutputForLLM(raw string, headLines, tailLines, maxChars int) (string, int, bool) {
	normalized := strings.ReplaceAll(raw, "\r\n", "\n")
	if normalized == "" {
		return "", 0, false
	}
	lines := strings.Split(strings.TrimRight(normalized, "\n"), "\n")
	total := len(lines)
	truncated := false

	var selected string
	if total > headLines+tailLines {
		truncated = true
		head := strings.Join(lines[:headLines], "\n")
		tail := strings.Join(lines[total-tailLines:], "\n")
		omitted := total - headLines - tailLines
		selected = fmt.Sprintf("%s\n... [%d lines omitted; %d total lines — inspect full output in terminal/logs] ...\n%s", head, omitted, total, tail)
	} else {
		selected = strings.Join(lines, "\n")
	}

	if maxChars > 0 && len(selected) > maxChars {
		truncated = true
		half := maxChars / 2
		selected = selected[:half] + "\n... [output byte-capped for model context] ...\n" + selected[len(selected)-half:]
	}
	return selected, total, truncated
}

func readBoundedLines(r io.Reader, startLine, endLine, maxBytes int) (string, int, bool, error) {
	if maxBytes <= 0 || maxBytes > 256*1024 {
		maxBytes = 64 * 1024
	}
	data, err := io.ReadAll(io.LimitReader(r, int64(maxBytes)+1))
	if err != nil {
		return "", 0, false, err
	}
	byteTruncated := len(data) > maxBytes
	if byteTruncated {
		data = data[:maxBytes]
	}
	text := strings.ReplaceAll(string(data), "\r\n", "\n")
	lines := strings.Split(text, "\n")
	total := len(lines)

	if startLine <= 0 {
		startLine = 1
	}
	if endLine <= 0 || endLine > total {
		endLine = total
	}
	if startLine > total {
		return "", total, byteTruncated, nil
	}
	slice := lines[startLine-1 : endLine]
	var b strings.Builder
	for i, line := range slice {
		if i > 0 {
			b.WriteByte('\n')
		}
		fmt.Fprintf(&b, "%d: %s", startLine+i, line)
	}
	return b.String(), total, byteTruncated || endLine < total, nil
}
