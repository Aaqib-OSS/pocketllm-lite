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
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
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

	// GET /v1/agents lists the 7 allow-listed agents
	resp = doAuthReq(t, http.MethodGet, ts.URL+"/v1/agents", token, nil)
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("expected 200 on /v1/agents, got %d", resp.StatusCode)
	}
	var listResp struct {
		Agents []AgentDescriptor `json:"agents"`
	}
	_ = json.NewDecoder(resp.Body).Decode(&listResp)
	_ = resp.Body.Close()
	if len(listResp.Agents) != 7 {
		t.Fatalf("expected 7 allow-listed agents, got %d", len(listResp.Agents))
	}
	foundIDs := map[string]bool{}
	for _, a := range listResp.Agents {
		foundIDs[a.ID] = true
		if a.ID == "claude" && a.Name != "Claude Agent" {
			t.Fatalf("Claude agent UI name must be 'Claude Agent', got %q", a.Name)
		}
	}
	for _, reqID := range []string{"agy", "opencode", "gemini", "qwen", "pi", "codex", "claude"} {
		if !foundIDs[reqID] {
			t.Fatalf("missing allow-listed agent %q in /v1/agents response", reqID)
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

func TestVersionProbeSucceedsWhenAChildKeepsOutputOpen(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("POSIX sh mock requires Unix")
	}
	script := filepath.Join(t.TempDir(), "forks.sh")
	if err := os.WriteFile(script, []byte("#!/bin/sh\nsleep 5 &\necho 1.2.3\n"), 0o755); err != nil {
		t.Fatal(err)
	}

	ver, diag, ok := probeCommandVersionWithEnv(10*time.Second, script, nil)
	if !ok || ver != "1.2.3" {
		t.Fatalf("expected version 1.2.3, got ok=%v version=%q diagnostic=%q", ok, ver, diag)
	}
}

func TestAgentRelayLineFramingReplayGapAndProcessGroupCleanup(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("POSIX sh mock and process group cleanup require Unix")
	}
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
			if isProcessAlive(childPid) {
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

	// Plain HTTP request to an unlisted host must ALSO be blocked with 403 and reported.
	conn2, err := net.DialTimeout("tcp", addr, 2*time.Second)
	if err != nil {
		t.Fatal(err)
	}
	defer conn2.Close()
	_, _ = io.WriteString(conn2, "GET http://plain-http.evil.example/leak HTTP/1.1\r\nHost: api.openai.com\r\n\r\n")
	br2 := bufio.NewReader(conn2)
	statusLine2, err := br2.ReadString('\n')
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(statusLine2, "403") {
		t.Fatalf("expected 403 for plain HTTP to unlisted host, got %q", statusLine2)
	}
	select {
	case host := <-blockedCh:
		if host != "plain-http.evil.example" {
			t.Fatalf("expected plain-http.evil.example, got %q", host)
		}
	case <-time.After(2 * time.Second):
		t.Fatalf("did not receive blocked host callback for plain HTTP request")
	}

	// Plain HTTP request to an allow-listed host must still be rejected (405; HTTPS CONNECT required).
	conn3, err := net.DialTimeout("tcp", addr, 2*time.Second)
	if err != nil {
		t.Fatal(err)
	}
	defer conn3.Close()
	_, _ = io.WriteString(conn3, "GET http://api.openai.com/v1/models HTTP/1.1\r\nHost: api.openai.com\r\n\r\n")
	br3 := bufio.NewReader(conn3)
	statusLine3, err := br3.ReadString('\n')
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(statusLine3, "405") {
		t.Fatalf("expected 405 for plain HTTP to allow-listed host, got %q", statusLine3)
	}
}

func TestEgressFilterSetsHTTPAndHTTPSProxyEnvVars(t *testing.T) {
	ts, bridge, token := newTestServer(t)
	bridge.agents.configDir = t.TempDir()

	scriptDir := t.TempDir()
	envOut := filepath.Join(scriptDir, "env.txt")
	var bin string
	var args, versionArgs []string
	if runtime.GOOS == "windows" {
		bin = "cmd.exe"
		batPath := filepath.Join(scriptDir, "dump-env.cmd")
		batBody := fmt.Sprintf("@echo off\r\n(\r\necho HTTP_PROXY=%%HTTP_PROXY%%\r\necho http_proxy=%%http_proxy%%\r\necho HTTPS_PROXY=%%HTTPS_PROXY%%\r\necho https_proxy=%%https_proxy%%\r\n) > %q\r\n", envOut)
		if err := os.WriteFile(batPath, []byte(batBody), 0o755); err != nil {
			t.Fatal(err)
		}
		args = []string{"/C", batPath}
	} else {
		mockScript := filepath.Join(scriptDir, "dump-env.sh")
		scriptBody := fmt.Sprintf(`#!/usr/bin/env sh
# The version check runs without the proxy; it must not write the output.
[ "$1" = --version ] && exit 0
printf 'HTTP_PROXY=%%s\nhttp_proxy=%%s\nHTTPS_PROXY=%%s\nhttps_proxy=%%s\n' "$HTTP_PROXY" "$http_proxy" "$HTTPS_PROXY" "$https_proxy" > %q
sleep 5
`, envOut)
		if err := os.WriteFile(mockScript, []byte(scriptBody), 0o755); err != nil {
			t.Fatal(err)
		}
		bin = mockScript
		versionArgs = []string{"--version"}
	}

	bridge.agents.testSpecOverride = map[string]agentAllowSpec{
		"codex": {
			id:           "codex",
			name:         "Codex",
			protocol:     "codex_app_server",
			binary:       bin,
			args:         args,
			versionArgs:  versionArgs,
			allowedHosts: []string{"api.openai.com"},
		},
	}

	resp := doAuthReq(t, http.MethodPost, ts.URL+"/v1/agents/codex/sessions", token, map[string]any{
		"egressFilter": true,
	})
	if resp.StatusCode != http.StatusCreated {
		bodyBytes, _ := io.ReadAll(resp.Body)
		t.Fatalf("expected 201, got %d: %s", resp.StatusCode, string(bodyBytes))
	}
	var sessInfo AgentSessionInfo
	_ = json.NewDecoder(resp.Body).Decode(&sessInfo)
	_ = resp.Body.Close()
	defer doAuthReq(t, http.MethodDelete, ts.URL+"/v1/agents/sessions/"+sessInfo.ID, token, nil)

	var content string
	for i := 0; i < 30; i++ {
		if b, err := os.ReadFile(envOut); err == nil && strings.Contains(string(b), "https_proxy=http") {
			content = string(b)
			break
		}
		time.Sleep(50 * time.Millisecond)
	}
	for _, key := range []string{"HTTP_PROXY=http://127.0.0.1:", "http_proxy=http://127.0.0.1:", "HTTPS_PROXY=http://127.0.0.1:", "https_proxy=http://127.0.0.1:"} {
		if !strings.Contains(content, key) {
			t.Fatalf("expected %q in agent env, got:\n%s", key, content)
		}
	}
}

func TestPiPermissionExtensionBuildModeWorkspaceContainment(t *testing.T) {
	nodeBin, err := exec.LookPath("node")
	if err != nil {
		t.Skip("node not available in PATH")
	}
	configDir := t.TempDir()
	extPath, err := ensurePiPermissionExtension(configDir)
	if err != nil {
		t.Fatalf("ensurePiPermissionExtension failed: %v", err)
	}

	workspace := t.TempDir()
	outside := t.TempDir()
	sshDir := filepath.Join(outside, ".ssh")
	if err := os.MkdirAll(sshDir, 0o700); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(filepath.Join(workspace, "lib"), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(workspace, "lib", "main.dart"), []byte("void main() {}\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	outsideFile := filepath.Join(outside, "secret.txt")
	if err := os.WriteFile(outsideFile, []byte("top-secret\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	symlinkOutside := filepath.Join(workspace, "escape_link.txt")
	hasSymlinks := os.Symlink(outsideFile, symlinkOutside) == nil
	danglingSSH := filepath.Join(workspace, "dangling_ssh")
	if hasSymlinks {
		_ = os.Symlink(filepath.Join(sshDir, "authorized_keys"), danglingSSH)
	}

	runnerPath := filepath.Join(configDir, "test_runner.mjs")
	runnerCode := fmt.Sprintf(`
import { pathToFileURL } from "node:url";
const mod = await import(pathToFileURL(%q).href);
const gate = mod.default;

let handler = null;
gate({ on(ev, fn) { if (ev === "tool_call") handler = fn; } });

async function runCall(toolName, input, mode, approve = false) {
  process.env.BLORPLE_PERMISSION_MODE = mode;
  process.env.BLORPLE_WORKSPACE = %q;
  let confirmCalled = false;
  const res = await handler({ toolName, input }, {
    hasUI: true,
    ui: {
      async confirm() {
        confirmCalled = true;
        return approve;
      },
    },
  });
  return { res, confirmCalled };
}

function assert(cond, msg) {
  if (!cond) {
    console.error("ASSERT FAILED:", msg);
    process.exit(1);
  }
}

// 1. Build mode auto-allows workspace-local read/grep/find/ls
for (const tc of [
  ["read", { path: "lib/main.dart" }],
  ["grep", { pattern: ".*", path: "lib" }],
  ["find", { path: "." }],
  ["ls", { path: "lib" }],
]) {
  const r = await runCall(tc[0], tc[1], "build");
  assert(r.res === undefined && !r.confirmCalled, "expected auto-allow for workspace " + tc[0] + ": " + JSON.stringify(r));
}

// 2. Build mode MUST NOT auto-allow outside-workspace reads (must prompt UI)
for (const tc of [
  ["read", { path: %q }],
  ["read", { path: "../secret.txt" }],
  ["read", { path: "lib/../../secret.txt" }],
  ["grep", { pattern: "secret", path: %q }],
  ["find", { path: %q }],
  ["ls", { path: %q }],
]) {
  const r = await runCall(tc[0], tc[1], "build", false);
  assert(r.confirmCalled && r.res?.block === true, "expected confirmation prompt for outside " + tc[0] + " " + JSON.stringify(tc[1]) + ": " + JSON.stringify(r));
}

// 3. Plan mode blocks embedded parent traversal in bash
{
  const r = await runCall("bash", { command: "cat lib/../../secret.txt" }, "plan");
  assert(r.res?.block === true && !r.confirmCalled, "expected plan block for embedded ..: " + JSON.stringify(r));
}

// 4. Glob-expanded credential bash command is hard-blocked in build mode without prompting
{
  const r = await runCall("bash", { command: "cat ~/.s*/id_ed25519" }, "build", true);
  assert(r.res?.block === true && !r.confirmCalled, "expected hard block for globbed ~/.s*: " + JSON.stringify(r));
}

// 5. Symlink escape in Build mode requires confirmation; dangling symlink to ~/.ssh is hard-blocked
if (%v) {
  const r1 = await runCall("read", { path: "escape_link.txt" }, "build", false);
  assert(r1.confirmCalled && r1.res?.block === true, "expected confirmation for symlink escape in build mode: " + JSON.stringify(r1));
  const r2 = await runCall("write", { path: "dangling_ssh", content: "x" }, "build", true);
  assert(r2.res?.block === true && !r2.confirmCalled, "expected hard block for dangling ssh symlink: " + JSON.stringify(r2));
}

console.log("PI_GATE_OK");
`, extPath, workspace, outsideFile, outside, outside, outside, hasSymlinks)
	if err := os.WriteFile(runnerPath, []byte(runnerCode), 0o644); err != nil {
		t.Fatal(err)
	}

	cmd := exec.Command(nodeBin, "--experimental-strip-types", runnerPath)
	cmd.Dir = workspace
	out, runErr := cmd.CombinedOutput()
	if runErr != nil {
		if strings.Contains(string(out), "bad option: --experimental-strip-types") {
			t.Skipf("node version does not support --experimental-strip-types: %s", string(out))
		}
		t.Fatalf("pi permission gate test failed: %v\noutput:\n%s", runErr, string(out))
	}
	if !strings.Contains(string(out), "PI_GATE_OK") {
		t.Fatalf("expected PI_GATE_OK, got:\n%s", string(out))
	}
}

func TestAgentCustomPathDiscoveryAndUninstall(t *testing.T) {
	ts, bridge, token := newTestServer(t)
	bridge.agents.configDir = t.TempDir()

	// Create a fake executable inside a dedicated custom agent folder.
	customDir := filepath.Join(t.TempDir(), "custom-opencode")
	binDir := filepath.Join(customDir, "bin")
	if err := os.MkdirAll(binDir, 0o755); err != nil {
		t.Fatal(err)
	}

	var binPath string
	if runtime.GOOS == "windows" {
		binPath = filepath.Join(binDir, "opencode.cmd")
		if err := os.WriteFile(binPath, []byte("@echo off\r\necho opencode 1.2.3\r\n"), 0o755); err != nil {
			t.Fatal(err)
		}
	} else {
		binPath = filepath.Join(binDir, "opencode")
		if err := os.WriteFile(binPath, []byte("#!/usr/bin/env sh\necho opencode 1.2.3\n"), 0o755); err != nil {
			t.Fatal(err)
		}
	}

	// Reject sensitive credential path registration
	resp := doAuthReq(t, http.MethodPost, ts.URL+"/v1/agents/opencode/path", token, map[string]any{
		"path": "~/.ssh",
	})
	if resp.StatusCode != http.StatusForbidden {
		t.Fatalf("expected 403 for credential path registration, got %d", resp.StatusCode)
	}
	_ = resp.Body.Close()

	// Register custom install directory — bridge should immediately detect it without restart
	resp = doAuthReq(t, http.MethodPost, ts.URL+"/v1/agents/opencode/path", token, map[string]any{
		"path": binPath,
	})
	if resp.StatusCode != http.StatusOK {
		body, _ := io.ReadAll(resp.Body)
		t.Fatalf("expected 200 registering custom path, got %d: %s", resp.StatusCode, string(body))
	}
	var desc AgentDescriptor
	_ = json.NewDecoder(resp.Body).Decode(&desc)
	_ = resp.Body.Close()

	if !desc.Installed || desc.State != "ready" {
		t.Fatalf("expected opencode installed+ready from custom path, got %+v", desc)
	}
	if desc.InstallPath != binPath {
		t.Fatalf("expected installPath %q, got %q", binPath, desc.InstallPath)
	}

	// Uninstall removes registered binary and clears custom path
	resp = doAuthReq(t, http.MethodDelete, ts.URL+"/v1/agents/opencode/install", token, nil)
	if resp.StatusCode != http.StatusOK {
		body, _ := io.ReadAll(resp.Body)
		t.Fatalf("expected 200 uninstalling agent, got %d: %s", resp.StatusCode, string(body))
	}
	_ = resp.Body.Close()

	if _, err := os.Stat(binPath); !os.IsNotExist(err) {
		t.Fatalf("expected custom binary %q to be deleted, stat err=%v", binPath, err)
	}
}

func TestCredentialFilePresentIgnoresEmptyAuthFile(t *testing.T) {
	rootfs := t.TempDir()
	authDir := filepath.Join(rootfs, "root", ".pi", "agent")
	if err := os.MkdirAll(authDir, 0o700); err != nil {
		t.Fatal(err)
	}
	spec := agentAllowSpec{credDirRel: filepath.Join(".pi", "agent", "auth.json"), credMinBytes: 2}
	resolved := resolvedAgentBinary{prootRootfs: rootfs}
	authFile := filepath.Join(authDir, "auth.json")

	if credentialFilePresent(spec, resolved) {
		t.Fatal("missing auth.json reported as signed in")
	}
	if err := os.WriteFile(authFile, []byte("{}"), 0o600); err != nil {
		t.Fatal(err)
	}
	if credentialFilePresent(spec, resolved) {
		t.Fatal(`auth.json holding "{}" reported as signed in`)
	}
	if err := os.WriteFile(authFile, []byte(`{"anthropic":{"type":"api"}}`), 0o600); err != nil {
		t.Fatal(err)
	}
	if !credentialFilePresent(spec, resolved) {
		t.Fatal("non-empty auth.json not reported as signed in")
	}
}

func TestScriptCommandResolvesEnvShebang(t *testing.T) {
	dir := t.TempDir()
	interp := filepath.Join(dir, "node")
	if err := os.WriteFile(interp, []byte("#!/bin/sh\n"), 0o755); err != nil {
		t.Fatal(err)
	}
	script := filepath.Join(dir, "cli.js")
	if err := os.WriteFile(script, []byte("#!/usr/bin/env node\nconsole.log(1)\n"), 0o755); err != nil {
		t.Fatal(err)
	}
	bin, args := scriptCommand(script, []string{"PATH=" + dir})
	if bin != interp || len(args) != 1 || args[0] != script {
		t.Fatalf("scriptCommand = %q %q, want %q [%q]", bin, args, interp, script)
	}
}
