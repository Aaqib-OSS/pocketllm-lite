package main

import (
	"testing"
	"time"
)

func newIdleTestSession(status string, detached time.Time, attached bool) *AgentSession {
	s := &AgentSession{
		info:        AgentSessionInfo{Status: status},
		subscribers: make(map[chan AgentRelayFrame]struct{}),
		detachedAt:  detached,
	}
	if attached {
		s.subscribers[make(chan AgentRelayFrame)] = struct{}{}
		s.detachedAt = time.Time{}
	}
	return s
}

func TestEvictIdleSessionPicksLongestDetached(t *testing.T) {
	now := time.Now()
	m := NewAgentManager(t.TempDir(), t.TempDir(), "custom", false, 3)
	m.sessions["attached"] = newIdleTestSession("running", time.Time{}, true)
	m.sessions["recent"] = newIdleTestSession("running", now.Add(-5*time.Second), false)
	m.sessions["old"] = newIdleTestSession("running", now.Add(-10*time.Minute), false)
	m.sessions["older-exited"] = newIdleTestSession("exited", now.Add(-time.Hour), false)

	if !m.evictIdleSession(now) {
		t.Fatal("expected an idle session to be evicted")
	}
	if _, ok := m.sessions["old"]; ok {
		t.Fatal("the longest-detached running session should be evicted")
	}
	for _, id := range []string{"attached", "recent", "older-exited"} {
		if _, ok := m.sessions[id]; !ok {
			t.Fatalf("session %q must be kept", id)
		}
	}
	// Only a recently detached and an attached session remain running.
	if m.evictIdleSession(now) {
		t.Fatal("sessions detached for under 30s or attached must not be evicted")
	}
}
