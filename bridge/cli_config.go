package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
)

const (
	defaultBridgePort   = 8765
	defaultMaxLogBytes  = 5 * 1024 * 1024 // 5 MiB; one .1 backup kept
	defaultSetupURL     = "https://www.blorple.app/setup.sh"
	defaultReleaseURL   = "https://www.blorple.app/bridge/SHA256SUMS.bridge"
	defaultVersionCheck = "https://www.blorple.app/bridge/version.txt"
)

// BridgeConfig is persisted at ~/.config/blorple-bridge/config.json.
type BridgeConfig struct {
	Port      int    `json:"port"`
	Workspace string `json:"workspace"`
	Backend   string `json:"backend"`
	Version   string `json:"version"`
}

func defaultConfigFile(configDir string) string {
	if configDir == "" {
		return ""
	}
	return filepath.Join(configDir, "config.json")
}

func defaultPIDFile(configDir string) string {
	if configDir == "" {
		return ""
	}
	return filepath.Join(configDir, "bridge.pid")
}

func defaultLogFile(configDir string) string {
	if configDir == "" {
		return ""
	}
	return filepath.Join(configDir, "bridge.log")
}

func defaultStartLockFile(configDir string) string {
	if configDir == "" {
		return ""
	}
	return filepath.Join(configDir, "start.lock")
}

func defaultWakeLockMarker(configDir string) string {
	if configDir == "" {
		return ""
	}
	return filepath.Join(configDir, "wakelock.owned")
}

func defaultWorkspaceDir(homeDir string) string {
	if homeDir == "" {
		homeDir, _ = os.UserHomeDir()
	}
	return filepath.Join(homeDir, "blorple_workspace")
}

func loadBridgeConfig(configDir, homeDir string) BridgeConfig {
	cfg := BridgeConfig{
		Port:      defaultBridgePort,
		Workspace: defaultWorkspaceDir(homeDir),
		Backend:   detectRuntimeBackend(),
		Version:   bridgeVersion,
	}
	if configDir == "" {
		return cfg
	}
	data, err := os.ReadFile(defaultConfigFile(configDir))
	if err != nil {
		return cfg
	}
	var disk BridgeConfig
	if err := json.Unmarshal(data, &disk); err != nil {
		return cfg
	}
	if disk.Port > 0 && disk.Port <= 65535 {
		cfg.Port = disk.Port
	}
	if strings.TrimSpace(disk.Workspace) != "" {
		cfg.Workspace = strings.TrimSpace(disk.Workspace)
	}
	if strings.TrimSpace(disk.Backend) != "" {
		cfg.Backend = strings.TrimSpace(disk.Backend)
	}
	if strings.TrimSpace(disk.Version) != "" {
		cfg.Version = strings.TrimSpace(disk.Version)
	}
	return cfg
}

func saveBridgeConfig(configDir string, cfg BridgeConfig) error {
	if configDir == "" {
		return errors.New("config directory is empty")
	}
	if err := os.MkdirAll(configDir, 0o700); err != nil {
		return fmt.Errorf("cannot create config directory: %w", err)
	}
	raw, err := json.MarshalIndent(cfg, "", "  ")
	if err != nil {
		return err
	}
	raw = append(raw, '\n')
	tmp, err := os.CreateTemp(configDir, ".config-*.tmp")
	if err != nil {
		return err
	}
	tmpPath := tmp.Name()
	cleanup := true
	defer func() {
		if cleanup {
			_ = os.Remove(tmpPath)
		}
	}()
	_ = tmp.Chmod(0o600)
	if _, err := tmp.Write(raw); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Sync(); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	if err := os.Rename(tmpPath, defaultConfigFile(configDir)); err != nil {
		return err
	}
	cleanup = false
	return nil
}

func writePIDFile(pidPath string, pid int) error {
	if pidPath == "" || pid <= 0 {
		return nil
	}
	if err := os.MkdirAll(filepath.Dir(pidPath), 0o700); err != nil {
		return err
	}
	return os.WriteFile(pidPath, []byte(strconv.Itoa(pid)+"\n"), 0o600)
}

func removePIDFileIfMatches(pidPath string, pid int) {
	if pidPath == "" {
		return
	}
	cur := readPIDFromFile(pidPath)
	if cur == 0 || cur == pid {
		_ = os.Remove(pidPath)
	}
}

// maskToken returns a human-recognizable masked access key such as
// "blrp_1a2b…9f8e7d" without ever exposing the full secret.
func maskToken(tok string) string {
	tok = strings.TrimSpace(tok)
	if tok == "" {
		return "(none)"
	}
	if len(tok) <= 12 {
		return "••••"
	}
	if strings.HasPrefix(tok, "blrp_") && len(tok) > 15 {
		return tok[:9] + "…" + tok[len(tok)-6:]
	}
	return tok[:4] + "…" + tok[len(tok)-4:]
}

// rotateLogIfNeeded renames logPath to logPath+".1" once its size reaches or
// exceeds maxBytes. Only one backup (.1) is retained.
func rotateLogIfNeeded(logPath string, maxBytes int64) error {
	if logPath == "" || maxBytes <= 0 {
		return nil
	}
	info, err := os.Stat(logPath)
	if err != nil {
		if errors.Is(err, os.ErrNotExist) {
			return nil
		}
		return err
	}
	if info.Size() < maxBytes {
		return nil
	}
	backup := logPath + ".1"
	_ = os.Remove(backup)
	return os.Rename(logPath, backup)
}

// rotatingLogWriter appends to logPath and rotates to logPath+".1" at maxBytes.
type rotatingLogWriter struct {
	mu       sync.Mutex
	path     string
	maxBytes int64
	file     *os.File
	size     int64
}

func newRotatingLogWriter(logPath string, maxBytes int64) (*rotatingLogWriter, error) {
	if err := os.MkdirAll(filepath.Dir(logPath), 0o700); err != nil {
		return nil, err
	}
	if maxBytes <= 0 {
		maxBytes = defaultMaxLogBytes
	}
	_ = rotateLogIfNeeded(logPath, maxBytes)
	f, err := os.OpenFile(logPath, os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o600)
	if err != nil {
		return nil, err
	}
	var size int64
	if info, err := f.Stat(); err == nil {
		size = info.Size()
	}
	return &rotatingLogWriter{
		path:     logPath,
		maxBytes: maxBytes,
		file:     f,
		size:     size,
	}, nil
}

func (w *rotatingLogWriter) Write(p []byte) (int, error) {
	w.mu.Lock()
	defer w.mu.Unlock()
	if w.file == nil {
		return 0, errors.New("log writer closed")
	}
	if w.size+int64(len(p)) > w.maxBytes && w.size > 0 {
		_ = w.file.Close()
		w.file = nil
		backup := w.path + ".1"
		_ = os.Remove(backup)
		_ = os.Rename(w.path, backup)
		f, err := os.OpenFile(w.path, os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o600)
		if err != nil {
			return 0, err
		}
		w.file = f
		w.size = 0
	}
	n, err := w.file.Write(p)
	w.size += int64(n)
	return n, err
}

func (w *rotatingLogWriter) Close() error {
	w.mu.Lock()
	defer w.mu.Unlock()
	if w.file == nil {
		return nil
	}
	f := w.file
	w.file = nil
	return f.Close()
}
