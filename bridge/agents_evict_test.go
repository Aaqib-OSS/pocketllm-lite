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

func TestEvictIdleSessionSparesWorkingAgent(t *testing.T) {
	now := time.Now()
	m := NewAgentManager(t.TempDir(), t.TempDir(), "custom", false, 2)
	working := newIdleTestSession("running", now.Add(-time.Hour), false)
	working.lastOutputAt = now.Add(-5 * time.Second)
	m.sessions["working"] = working
	m.sessions["silent"] = newIdleTestSession("running", now.Add(-time.Minute), false)

	if !m.evictIdleSession(now) {
		t.Fatal("expected the silent session to be evicted")
	}
	if _, ok := m.sessions["working"]; !ok {
		t.Fatal("an agent that still writes must be kept, however long the app is away")
	}
	if m.evictIdleSession(now) {
		t.Fatal("a working agent must never give up its slot")
	}
}

func TestCloseAbandonedSessions(t *testing.T) {
	now := time.Now()
	m := NewAgentManager(t.TempDir(), t.TempDir(), "custom", false, 6)
	m.sessions["attached"] = newIdleTestSession("running", time.Time{}, true)
	m.sessions["overnight"] = newIdleTestSession("running", now.Add(-9*time.Hour), false)
	working := newIdleTestSession("running", now.Add(-48*time.Hour), false)
	working.lastOutputAt = now.Add(-time.Hour)
	m.sessions["working"] = working
	abandoned := newIdleTestSession("running", now.Add(-13*time.Hour), false)
	m.sessions["abandoned"] = abandoned
	m.sessions["finished"] = newIdleTestSession("exited", now.Add(-48*time.Hour), false)

	if n := m.closeAbandoned(now); n != 2 {
		t.Fatalf("closed %d sessions, want 2", n)
	}
	if !abandoned.closed {
		t.Fatal("the abandoned agent must be stopped")
	}
	for _, id := range []string{"attached", "overnight", "working"} {
		if _, ok := m.sessions[id]; !ok {
			t.Fatalf("session %q must be kept", id)
		}
	}
}

func TestAgentOutputCountsAsWork(t *testing.T) {
	s := newIdleTestSession("running", time.Now().Add(-time.Hour), false)
	s.appendFrame(AgentRelayFrame{Type: "line", Data: "{}"})
	if idle, running, ok := s.idleFor(time.Now()); !ok || !running || idle > time.Minute {
		t.Fatalf("idle %v running %v ok %v after a line of output", idle, running, ok)
	}
}
