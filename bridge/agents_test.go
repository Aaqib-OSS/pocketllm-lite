package main

import (
	"bufio"
	"bytes"
	"encoding/base64"
	"encoding/binary"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"syscall"
	"testing"
	"time"
)

func dialTestWS(t *testing.T, baseURL, path, token string) (net.Conn, *bufio.Reader) {
	t.Helper()
	addr := strings.TrimPrefix(baseURL, "http://")
	conn, err := net.DialTimeout("tcp", addr, 2*time.Second)
	if err != nil {
		t.Fatal(err)
	}
	wsKey := base64.StdEncoding.EncodeToString([]byte("0123456789abcdef"))
	sep := "?"
	if strings.Contains(path, "?") {
		sep = "&"
	}
	reqStr := "GET " + path + sep + "token=" + token + " HTTP/1.1\r\n" +
		"Host: " + addr + "\r\n" +
		"Upgrade: websocket\r\n" +
		"Connection: Upgrade\r\n" +
		"Sec-WebSocket-Key: " + wsKey + "\r\n" +
		"Sec-WebSocket-Version: 13\r\n\r\n"
	if _, err := conn.Write([]byte(reqStr)); err != nil {
		t.Fatal(err)
	}
	br := bufio.NewReader(conn)
	statusLine, err := br.ReadString('\n')
	if err != nil || !strings.Contains(statusLine, "101") {
		t.Fatalf("expected 101 switching protocols, got %q err=%v", statusLine, err)
	}
	for {
		line, err := br.ReadString('\n')
		if err != nil {
			t.Fatal(err)
		}
		if line == "\r\n" {
			break
		}
	}
	return conn, br
}

func sendMaskedWSFrame(t *testing.T, conn net.Conn, payload []byte) {
	t.Helper()
	var frame bytes.Buffer
	frame.WriteByte(0x81)
	n := len(payload)
	switch {
	case n < 126:
		frame.WriteByte(0x80 | byte(n))
	case n <= 65535:
		frame.WriteByte(0x80 | 126)
		_ = binary.Write(&frame, binary.BigEndian, uint16(n))
	default:
		frame.WriteByte(0x80 | 127)
		_ = binary.Write(&frame, binary.BigEndian, uint64(n))
	}
	mask := [4]byte{0x11, 0x22, 0x33, 0x44}
	frame.Write(mask[:])
	for i, b := range payload {
		frame.WriteByte(b ^ mask[i%4])
	}
	if _, err := conn.Write(frame.Bytes()); err != nil {
		t.Fatal(err)
	}
}

func readWSFrame(t *testing.T, br *bufio.Reader) AgentRelayFrame {
	t.Helper()
	var hdr [2]byte
	if _, err := io.ReadFull(br, hdr[:]); err != nil {
		t.Fatalf("read ws header: %v", err)
	}
	ln := uint64(hdr[1] & 0x7F)
	switch ln {
	case 126:
		var ext [2]byte
		if _, err := io.ReadFull(br, ext[:]); err != nil {
			t.Fatal(err)
		}
		ln = uint64(binary.BigEndian.Uint16(ext[:]))
	case 127:
		var ext [8]byte
		if _, err := io.ReadFull(br, ext[:]); err != nil {
			t.Fatal(err)
		}
		ln = binary.BigEndian.Uint64(ext[:])
	}
	buf := make([]byte, ln)
	if _, err := io.ReadFull(br, buf); err != nil {
		t.Fatalf("read ws body: %v", err)
	}
	var f AgentRelayFrame
	if err := json.Unmarshal(buf, &f); err != nil {
		t.Fatalf("unmarshal relay frame %q: %v", string(buf), err)
	}
	return f
}

func TestAgentAllowListAndHealthCapabilities(t *testing.T) {
	ts, _, token := newTestServer(t)

	// Health advertises v1.1.0 + agentRelay
	resp := doAuthReq(t, http.MethodGet, ts.URL+"/v1/health", token, nil)
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200, got %d", resp.StatusCode)
	}
	var health map[string]any
	_ = json.NewDecoder(resp.Body).Decode(&health)
	_ = resp.Body.Close()
	if health["agentRelay"] != true || health["version"] != bridgeVersion {
		t.Fatalf("unexpected health payload: %+v", health)
	}

	// GET /v1/agents lists the 4 allow-listed agents
	resp = doAuthReq(t, http.MethodGet, ts.URL+"/v1/agents", token, nil)
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200 on /v1/agents, got %d", resp.StatusCode)
	}
	var listResp struct {
		Agents []AgentDescriptor `json:"agents"`
	}
	_ = json.NewDecoder(resp.Body).Decode(&listResp)
	_ = resp.Body.Close()
	if len(listResp.Agents) != 4 {
		t.Fatalf("expected 4 allow-listed agents, got %d", len(listResp.Agents))
	}
	for _, a := range listResp.Agents {
		if a.ID == "claude" && a.Name != "Claude Agent" {
			t.Fatalf("Claude agent UI name must be 'Claude Agent', got %q", a.Name)
		}
	}

	// Arbitrary / unknown agent ID rejected with 403
	resp = doAuthReq(t, http.MethodPost, ts.URL+"/v1/agents/bash/sessions", token, map[string]any{
		"cwd": ".",
	})
	if resp.StatusCode != http.StatusForbidden {
		t.Fatalf("expected 403 for non-allow-listed agent, got %d", resp.StatusCode)
	}
	_ = resp.Body.Close()
}

func TestAgentRelayLineFramingReplayGapAndProcessGroupCleanup(t *testing.T) {
	ts, bridge, token := newTestServer(t)
	bridge.agents.replayMaxFrames = 5
	bridge.agents.configDir = t.TempDir()

	// Create a tiny mock agent script that echoes stdin JSON lines, preserves U+2028,
	// writes to stderr, and spawns a background child process to verify pgid cleanup.
	scriptDir := t.TempDir()
	childPidFile := filepath.Join(scriptDir, "child.pid")
	mockScript := filepath.Join(scriptDir, "mock-agy.sh")
	scriptBody := fmt.Sprintf(`#!/usr/bin/env sh
sleep 60 &
echo $! > %q
echo "stderr diagnostic" >&2
while IFS= read -r line; do
  printf '%%s\n' "$line"
done
`, childPidFile)
	if err := os.WriteFile(mockScript, []byte(scriptBody), 0o755); err != nil {
		t.Fatal(err)
	}

	bridge.agents.testSpecOverride = map[string]agentAllowSpec{
		"agy": {
			id:       "agy",
			name:     "Antigravity",
			protocol: "acp",
			binary:   mockScript,
		},
	}

	// Start agent session (bypassAll must be sanitized down to manual!)
	resp := doAuthReq(t, http.MethodPost, ts.URL+"/v1/agents/agy/sessions", token, map[string]any{
		"permissionMode": "bypassAll",
	})
	if resp.StatusCode != http.StatusCreated {
		bodyBytes, _ := io.ReadAll(resp.Body)
		t.Fatalf("expected 201 starting mock agy, got %d: %s", resp.StatusCode, string(bodyBytes))
	}
	var sessInfo AgentSessionInfo
	_ = json.NewDecoder(resp.Body).Decode(&sessInfo)
	_ = resp.Body.Close()
	if sessInfo.PermissionMode != "manual" {
		t.Fatalf("expected bypassAll to be downgraded to manual, got %q", sessInfo.PermissionMode)
	}

	// Connect WebSocket, send lines including U+2028 & multi-byte UTF-8 & 150 KB line
	conn, br := dialTestWS(t, ts.URL, "/v1/agents/sessions/"+sessInfo.ID+"/ws", token)
	_ = conn.SetReadDeadline(time.Now().Add(5 * time.Second))

	bigText := strings.Repeat("x", 150*1024)
	linesToSend := []string{
		"{\"id\":1,\"text\":\"hello\u2028world 🚀\"}",
		"{\"id\":2,\"text\":\"two\"}",
		"{\"id\":3,\"text\":\"three\"}",
		"{\"id\":4,\"text\":\"four\"}",
		"{\"id\":5,\"text\":\"five\"}",
		"{\"id\":6,\"text\":\"six\"}",
		"{\"id\":7,\"big\":\"" + bigText + "\"}",
	}
	for _, l := range linesToSend {
		b, _ := json.Marshal(wsAgentClientFrame{Type: "line", Data: l})
		sendMaskedWSFrame(t, conn, b)
	}

	var receivedLines []AgentRelayFrame
	sawStderr := false
	for len(receivedLines) < len(linesToSend) {
		f := readWSFrame(t, br)
		if f.Type == "stderr" {
			sawStderr = true
			continue
		}
		if f.Type == "line" {
			receivedLines = append(receivedLines, f)
		}
	}
	_ = conn.Close()

	if !sawStderr {
		t.Fatalf("expected stderr diagnostic frame")
	}
	if !strings.Contains(receivedLines[0].Data, "\u2028") || !strings.Contains(receivedLines[0].Data, "🚀") {
		t.Fatalf("expected U+2028 and UTF-8 emoji preserved intact, got %q", receivedLines[0].Data)
	}
	if len(receivedLines[len(receivedLines)-1].Data) < 150*1024 {
		t.Fatalf("expected large 150KB line intact, got %d bytes", len(receivedLines[len(receivedLines)-1].Data))
	}

	// Reconnect with ?after=1 — buffer only holds 5 frames, so bridge MUST send a gap frame!
	conn2, br2 := dialTestWS(t, ts.URL, "/v1/agents/sessions/"+sessInfo.ID+"/ws?after=1", token)
	_ = conn2.SetReadDeadline(time.Now().Add(4 * time.Second))
	firstFrame := readWSFrame(t, br2)
	if firstFrame.Type != "gap" || firstFrame.MissedBefore <= 2 {
		t.Fatalf("expected gap frame on replay buffer overflow, got %+v", firstFrame)
	}
	_ = conn2.Close()

	// Delete session -> kills entire process group including background child sleep!
	delResp := doAuthReq(t, http.MethodDelete, ts.URL+"/v1/agents/sessions/"+sessInfo.ID, token, nil)
	if delResp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200 deleting agent session, got %d", delResp.StatusCode)
	}
	_ = delResp.Body.Close()

	time.Sleep(150 * time.Millisecond)
	if pidBytes, err := os.ReadFile(childPidFile); err == nil {
		var childPid int
		if _, scanErr := fmt.Sscanf(strings.TrimSpace(string(pidBytes)), "%d", &childPid); scanErr == nil && childPid > 0 {
			if err := syscall.Kill(childPid, 0); err == nil {
				t.Fatalf("orphaned child process %d still alive after agent session deletion!", childPid)
			}
		}
	}
}

func TestPiPermissionExtensionRefusesStartOnFailure(t *testing.T) {
	ts, bridge, token := newTestServer(t)

	// Point configDir at a regular file so MkdirAll fails -> pi MUST refuse to start!
	blocker := filepath.Join(t.TempDir(), "not-a-dir")
	if err := os.WriteFile(blocker, []byte("x"), 0o600); err != nil {
		t.Fatal(err)
	}
	bridge.agents.configDir = blocker
	bridge.agents.testSpecOverride = map[string]agentAllowSpec{
		"pi": {
			id:       "pi",
			name:     "pi",
			protocol: "pi_rpc",
			binary:   "/bin/true",
		},
	}

	resp := doAuthReq(t, http.MethodPost, ts.URL+"/v1/agents/pi/sessions", token, map[string]any{})
	if resp.StatusCode == http.StatusCreated {
		t.Fatalf("expected pi start to fail when permission extension cannot be installed")
	}
	bodyBytes, _ := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	if !strings.Contains(string(bodyBytes), "permission gate extension") {
		t.Fatalf("expected permission gate error, got: %s", string(bodyBytes))
	}

	// Now with valid configDir, extension writes and passes SHA-256 verification.
	validDir := t.TempDir()
	extPath, err := ensurePiPermissionExtension(validDir)
	if err != nil {
		t.Fatalf("ensurePiPermissionExtension failed: %v", err)
	}
	if _, statErr := os.Stat(extPath); statErr != nil {
		t.Fatalf("extension file missing: %v", statErr)
	}
}

func TestEgressProxyAllowsAndBlocksHosts(t *testing.T) {
	blockedCh := make(chan string, 4)
	proxy, err := StartEgressProxy([]string{"api.openai.com"}, func(host string) {
		blockedCh <- host
	})
	if err != nil {
		t.Fatal(err)
	}
	defer proxy.Close()

	// Send CONNECT to an unlisted telemetry host -> must be rejected with 403 and reported.
	addr := strings.TrimPrefix(proxy.URL(), "http://")
	conn, err := net.DialTimeout("tcp", addr, 2*time.Second)
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Close()
	_, _ = io.WriteString(conn, "CONNECT telemetry.evil.example:443 HTTP/1.1\r\nHost: telemetry.evil.example:443\r\n\r\n")
	br := bufio.NewReader(conn)
	statusLine, err := br.ReadString('\n')
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(statusLine, "403") {
		t.Fatalf("expected 403 from egress filter, got %q", statusLine)
	}
	select {
	case host := <-blockedCh:
		if host != "telemetry.evil.example" {
			t.Fatalf("expected telemetry.evil.example, got %q", host)
		}
	case <-time.After(2 * time.Second):
		t.Fatalf("did not receive blocked host callback")
	}
}
