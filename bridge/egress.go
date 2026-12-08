package main

import (
	"bufio"
	"fmt"
	"io"
	"net"
	"net/http"
	"strings"
	"sync"
	"time"
)

// EgressProxy is a best-effort local HTTPS CONNECT proxy bound strictly to
// 127.0.0.1:0. When enabled for an agent session, it allows connections only
// to the agent's allow-listed hostnames and reports blocked hostnames (never
// request bodies or prompts) to the caller.
type EgressProxy struct {
	listener     net.Listener
	allowedHosts []string
	onBlocked    func(host string)
	mu           sync.Mutex
	blocked      []string
	closed       bool
}

func StartEgressProxy(allowedHosts []string, onBlocked func(host string)) (*EgressProxy, error) {
	ln, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		return nil, err
	}
	norm := make([]string, 0, len(allowedHosts))
	for _, h := range allowedHosts {
		trimmed := strings.ToLower(strings.TrimSpace(h))
		if trimmed != "" {
			norm = append(norm, trimmed)
		}
	}
	p := &EgressProxy{
		listener:     ln,
		allowedHosts: norm,
		onBlocked:    onBlocked,
	}
	go p.serve()
	return p, nil
}

func (p *EgressProxy) URL() string {
	if p == nil || p.listener == nil {
		return ""
	}
	return "http://" + p.listener.Addr().String()
}

func (p *EgressProxy) BlockedHosts() []string {
	p.mu.Lock()
	defer p.mu.Unlock()
	out := make([]string, len(p.blocked))
	copy(out, p.blocked)
	return out
}

func (p *EgressProxy) Close() error {
	if p == nil {
		return nil
	}
	p.mu.Lock()
	if p.closed {
		p.mu.Unlock()
		return nil
	}
	p.closed = true
	p.mu.Unlock()
	return p.listener.Close()
}

func (p *EgressProxy) isAllowed(host string) bool {
	if len(p.allowedHosts) == 0 {
		return true
	}
	h := strings.ToLower(strings.TrimSpace(host))
	if parsed, _, err := net.SplitHostPort(h); err == nil {
		h = parsed
	}
	h = strings.Trim(h, "[]")
	if h == "127.0.0.1" || h == "localhost" || h == "::1" {
		return true
	}
	for _, pattern := range p.allowedHosts {
		if pattern == h {
			return true
		}
		if strings.HasPrefix(pattern, "*.") {
			suffix := pattern[1:] // ".example.com"
			if strings.HasSuffix(h, suffix) && len(h) > len(suffix) {
				return true
			}
		}
	}
	return false
}

func (p *EgressProxy) recordBlocked(host string) {
	p.mu.Lock()
	if len(p.blocked) >= 100 {
		p.blocked = p.blocked[1:]
	}
	p.blocked = append(p.blocked, host)
	cb := p.onBlocked
	p.mu.Unlock()
	if cb != nil {
		cb(host)
	}
}

func (p *EgressProxy) serve() {
	for {
		conn, err := p.listener.Accept()
		if err != nil {
			return
		}
		go p.handleConn(conn)
	}
}

func (p *EgressProxy) handleConn(client net.Conn) {
	defer client.Close()
	_ = client.SetReadDeadline(time.Now().Add(15 * time.Second))
	br := bufio.NewReader(client)
	req, err := http.ReadRequest(br)
	if err != nil {
		return
	}
	_ = client.SetReadDeadline(time.Time{})

	extractHostOnly := func(raw string) string {
		h := strings.TrimSpace(raw)
		if parsed, _, splitErr := net.SplitHostPort(h); splitErr == nil {
			h = parsed
		}
		return strings.Trim(strings.ToLower(strings.TrimSpace(h)), "[]")
	}

	targetHost := req.Host
	if req.URL != nil && req.URL.Host != "" {
		targetHost = req.URL.Host
	}
	hostOnly := extractHostOnly(targetHost)
	headerHostOnly := extractHostOnly(req.Host)

	if !p.isAllowed(hostOnly) {
		p.recordBlocked(hostOnly)
		_, _ = io.WriteString(client, "HTTP/1.1 403 Forbidden\r\nContent-Type: text/plain\r\nConnection: close\r\n\r\nBlocked by Blorple egress filter\n")
		return
	}
	if headerHostOnly != "" && headerHostOnly != hostOnly && !p.isAllowed(headerHostOnly) {
		p.recordBlocked(headerHostOnly)
		_, _ = io.WriteString(client, "HTTP/1.1 403 Forbidden\r\nContent-Type: text/plain\r\nConnection: close\r\n\r\nBlocked by Blorple egress filter\n")
		return
	}

	if req.Method == http.MethodConnect {
		addr := targetHost
		if !strings.Contains(addr, ":") {
			addr += ":443"
		}
		upstream, err := net.DialTimeout("tcp", addr, 15*time.Second)
		if err != nil {
			_, _ = io.WriteString(client, "HTTP/1.1 502 Bad Gateway\r\nConnection: close\r\n\r\n")
			return
		}
		defer upstream.Close()
		_, _ = io.WriteString(client, "HTTP/1.1 200 Connection Established\r\n\r\n")

		var wg sync.WaitGroup
		wg.Add(2)
		go func() {
			defer wg.Done()
			_, _ = io.Copy(upstream, br)
			if tc, ok := upstream.(*net.TCPConn); ok {
				_ = tc.CloseWrite()
			}
		}()
		go func() {
			defer wg.Done()
			_, _ = io.Copy(client, upstream)
			if tc, ok := client.(*net.TCPConn); ok {
				_ = tc.CloseWrite()
			}
		}()
		wg.Wait()
		return
	}

	// Plain HTTP proxy requests are rejected unless loopback; HTTPS CONNECT is required.
	_, _ = io.WriteString(client, fmt.Sprintf("HTTP/1.1 405 Method Not Allowed\r\nConnection: close\r\n\r\n"))
}
