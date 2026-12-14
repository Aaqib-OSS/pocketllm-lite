package main

import (
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
	"time"
	"unicode/utf8"
)

func TestJobHistory_PersistsFinishedJobAndReloadsViaHTTP(t *testing.T) {
	workspace := t.TempDir()
	configDir := filepath.Join(t.TempDir(), "cfg")
	token := "blrp_history_test_token_0123456789abcdef0123456789abcdef"

	bridge1 := NewBridgeServerWithConfigDir(token, workspace, configDir, "termux", false, false, 4, 8)
	ts1 := httptest.NewServer(bridge1.Handler())

	resp := doAuthReq(t, http.MethodPost, ts1.URL+"/v1/exec", token, map[string]any{
		"sessionId": "hist-sess",
		"title":     "Echo history test",
		"command":   "echo persisted_job_marker_42",
	})
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200 on exec, got %d", resp.StatusCode)
	}
	var execRes ExecResponse
	_ = json.NewDecoder(resp.Body).Decode(&execRes)
	_ = resp.Body.Close()
	if execRes.JobID == "" || execRes.Status != "completed" {
		t.Fatalf("unexpected exec response: %+v", execRes)
	}

	ts1.Close()
	bridge1.Close()

	historyPath := defaultJobsHistoryFile(configDir)
	info, err := os.Stat(historyPath)
	if err != nil {
		t.Fatalf("expected jobs.jsonl to exist: %v", err)
	}
	if runtime.GOOS != "windows" && info.Mode().Perm() != 0o600 {
		t.Fatalf("expected jobs.jsonl mode 0600, got %04o", info.Mode().Perm())
	}

	// Reload into a brand new bridge server using the same configDir.
	bridge2 := NewBridgeServerWithConfigDir(token, workspace, configDir, "termux", false, false, 4, 8)
	ts2 := httptest.NewServer(bridge2.Handler())
	defer ts2.Close()
	defer bridge2.Close()

	listResp := doAuthReq(t, http.MethodGet, ts2.URL+"/v1/jobs", token, nil)
	if listResp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200 on /v1/jobs, got %d", listResp.StatusCode)
	}
	var listBody struct {
		Jobs []JobInfo `json:"jobs"`
	}
	_ = json.NewDecoder(listResp.Body).Decode(&listBody)
	_ = listResp.Body.Close()

	if len(listBody.Jobs) != 1 || listBody.Jobs[0].ID != execRes.JobID {
		t.Fatalf("expected reloaded job %s, got %+v", execRes.JobID, listBody.Jobs)
	}
	if listBody.Jobs[0].Status != "completed" {
		t.Fatalf("expected reloaded status completed, got %q", listBody.Jobs[0].Status)
	}

	logsResp := doAuthReq(t, http.MethodGet, ts2.URL+"/v1/jobs/"+execRes.JobID+"/logs", token, nil)
	if logsResp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200 on job logs, got %d", logsResp.StatusCode)
	}
	var logsBody map[string]any
	_ = json.NewDecoder(logsResp.Body).Decode(&logsBody)
	_ = logsResp.Body.Close()
	if !strings.Contains(logsBody["logs"].(string), "persisted_job_marker_42") {
		t.Fatalf("expected persisted log output, got %+v", logsBody)
	}
}

func TestJobHistory_RunningAtCrashOrShutdownLoadsAsInterrupted(t *testing.T) {
	// 1. Crash simulation: a job recorded on disk as "running" reloads as "interrupted".
	historyPath := filepath.Join(t.TempDir(), "jobs.jsonl")
	runningRec := persistedJobRecord{
		JobInfo: JobInfo{
			ID:        "job_crashed01",
			Title:     "Crashed job",
			Command:   "sleep 99",
			Status:    "running",
			StartedAt: time.Now().UTC().Add(-10 * time.Second),
		},
		Logs: "partial output before kill\n",
	}
	encoded, err := json.Marshal(runningRec)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(historyPath, append(encoded, '\n'), 0o600); err != nil {
		t.Fatal(err)
	}

	reloaded := NewJobManagerWithHistory(8, historyPath)
	job, ok := reloaded.Get("job_crashed01")
	if !ok {
		t.Fatalf("expected crashed job to be loaded")
	}
	if got := job.Snapshot().Status; got != "interrupted" {
		t.Fatalf("expected running job on disk to reload as interrupted, got %q", got)
	}
	if !strings.Contains(job.Logs(), "partial output before kill") {
		t.Fatalf("expected partial logs to survive reload, got %q", job.Logs())
	}

	// 2. Graceful shutdown: running background job becomes "interrupted" on disk.
	shutdownHistory := filepath.Join(t.TempDir(), "shutdown_jobs.jsonl")
	jm := NewJobManagerWithHistory(8, shutdownHistory)
	res, err := jm.Execute(ExecRequest{
		Command:    "sleep 10",
		Title:      "Shutdown target",
		Background: true,
	}, t.TempDir(), nil)
	if err != nil {
		t.Fatalf("Execute background failed: %v", err)
	}
	jm.Shutdown()

	jmAfter := NewJobManagerWithHistory(8, shutdownHistory)
	afterJob, ok := jmAfter.Get(res.JobID)
	if !ok {
		t.Fatalf("expected background job %s after shutdown reload", res.JobID)
	}
	if got := afterJob.Snapshot().Status; got != "interrupted" {
		t.Fatalf("expected interrupted after graceful shutdown, got %q", got)
	}
}

func TestJobHistory_CapsLogsToLast64KBAndValidUTF8(t *testing.T) {
	historyPath := filepath.Join(t.TempDir(), "jobs.jsonl")
	jm := NewJobManagerWithHistory(8, historyPath)

	// Build > 96 KiB output with multi-byte UTF-8 characters and distinct head/tail markers.
	headMarker := "HEAD_MARKER_SHOULD_BE_DROPPED\n"
	tailMarker := "\nTAIL_MARKER_MUST_SURVIVE"
	body := strings.Repeat("é", 48*1024) // 96 KiB (2 bytes per rune)
	fullLog := headMarker + body + tailMarker

	job := &managedJob{
		info: JobInfo{
			ID:        "job_biglog01",
			Title:     "Big log",
			Command:   "cat big",
			Status:    "completed",
			StartedAt: time.Now().UTC(),
		},
	}
	job.WriteLog([]byte(fullLog))
	jm.mu.Lock()
	jm.jobs[job.info.ID] = job
	jm.order = append(jm.order, job.info.ID)
	jm.mu.Unlock()
	jm.persistHistory()

	reloaded := NewJobManagerWithHistory(8, historyPath)
	got, ok := reloaded.Get("job_biglog01")
	if !ok {
		t.Fatalf("expected job_biglog01 to reload")
	}
	gotLogs := got.Logs()
	if len(gotLogs) > maxPersistedJobLogBytes {
		t.Fatalf("expected persisted logs <= %d bytes, got %d", maxPersistedJobLogBytes, len(gotLogs))
	}
	if !utf8.ValidString(gotLogs) {
		t.Fatalf("persisted logs split a UTF-8 rune boundary")
	}
	if strings.Contains(gotLogs, "HEAD_MARKER_SHOULD_BE_DROPPED") {
		t.Fatalf("expected old head bytes to be trimmed")
	}
	if !strings.HasSuffix(gotLogs, tailMarker) {
		t.Fatalf("expected tail marker to be preserved")
	}
}

func TestJobHistory_CapsToLast100Jobs(t *testing.T) {
	historyPath := filepath.Join(t.TempDir(), "jobs.jsonl")
	var b strings.Builder
	base := time.Now().UTC().Add(-200 * time.Second)
	for i := 1; i <= 105; i++ {
		rec := persistedJobRecord{
			JobInfo: JobInfo{
				ID:        fmt.Sprintf("job_%03d", i),
				Title:     fmt.Sprintf("Job %d", i),
				Command:   fmt.Sprintf("echo %d", i),
				Status:    "completed",
				StartedAt: base.Add(time.Duration(i) * time.Second),
			},
			Logs: fmt.Sprintf("out %d\n", i),
		}
		enc, _ := json.Marshal(rec)
		b.Write(enc)
		b.WriteByte('\n')
	}
	if err := os.WriteFile(historyPath, []byte(b.String()), 0o600); err != nil {
		t.Fatal(err)
	}

	jm := NewJobManagerWithHistory(8, historyPath)
	list := jm.List()
	if len(list) != maxJobHistoryEntries {
		t.Fatalf("expected %d jobs, got %d", maxJobHistoryEntries, len(list))
	}
	// List() returns newest first.
	if list[0].ID != "job_105" {
		t.Fatalf("expected newest job_105 first, got %s", list[0].ID)
	}
	if list[len(list)-1].ID != "job_006" {
		t.Fatalf("expected oldest retained job_006 last, got %s", list[len(list)-1].ID)
	}
	if _, ok := jm.Get("job_005"); ok {
		t.Fatalf("expected job_005 to be evicted")
	}

	// Persisting again rewrites the file trimmed to 100 lines.
	jm.persistHistory()
	raw, err := os.ReadFile(historyPath)
	if err != nil {
		t.Fatal(err)
	}
	lines := strings.Split(strings.TrimSpace(string(raw)), "\n")
	if len(lines) != maxJobHistoryEntries {
		t.Fatalf("expected %d lines on disk after persist, got %d", maxJobHistoryEntries, len(lines))
	}
}

func TestJobHistory_SkipsCorruptAndHalfWrittenLines(t *testing.T) {
	historyPath := filepath.Join(t.TempDir(), "jobs.jsonl")
	rec1, _ := json.Marshal(persistedJobRecord{
		JobInfo: JobInfo{ID: "job_good1", Command: "echo 1", Status: "completed", StartedAt: time.Now().UTC()},
		Logs:    "one\n",
	})
	rec2, _ := json.Marshal(persistedJobRecord{
		JobInfo: JobInfo{ID: "job_good2", Command: "echo 2", Status: "failed", StartedAt: time.Now().UTC()},
		Logs:    "two\n",
	})

	content := string(rec1) + "\n" +
		"{not valid json at all\n" +
		"   \n" +
		`{"id":"","status":"completed"}` + "\n" +
		string(rec2) + "\n" +
		`{"id":"job_half","command":"echo 3","status":"comp` // truncated final line without newline

	if err := os.WriteFile(historyPath, []byte(content), 0o600); err != nil {
		t.Fatal(err)
	}

	jm := NewJobManagerWithHistory(8, historyPath)
	list := jm.List()
	if len(list) != 2 {
		t.Fatalf("expected 2 valid jobs loaded, got %d (%+v)", len(list), list)
	}
	if _, ok := jm.Get("job_good1"); !ok {
		t.Fatalf("expected job_good1 to load")
	}
	if _, ok := jm.Get("job_good2"); !ok {
		t.Fatalf("expected job_good2 to load")
	}
}

func TestHealthReportsProcessCount(t *testing.T) {
	ts, _, token := newTestServer(t)

	resp := doAuthReq(t, http.MethodGet, ts.URL+"/v1/health", token, nil)
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200 on /v1/health, got %d", resp.StatusCode)
	}
	var health map[string]any
	if err := json.NewDecoder(resp.Body).Decode(&health); err != nil {
		t.Fatal(err)
	}
	_ = resp.Body.Close()

	rawCount, ok := health["processCount"]
	if !ok {
		t.Fatalf("expected processCount in /v1/health payload: %+v", health)
	}
	countFloat, ok := rawCount.(float64)
	if !ok {
		t.Fatalf("expected numeric processCount, got %T (%v)", rawCount, rawCount)
	}
	if runtime.GOOS == "linux" || runtime.GOOS == "android" {
		if countFloat < 1 {
			t.Fatalf("expected processCount >= 1 on %s, got %v", runtime.GOOS, countFloat)
		}
	} else if countFloat < 0 {
		t.Fatalf("expected non-negative processCount, got %v", countFloat)
	}
}
