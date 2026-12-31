//go:build linux || android || darwin

package main

import (
	"testing"
	"time"
)

// A shell that ended by itself has closed its terminal already. Deleting it
// must still work, not answer that the file is closed.
func TestDeleteSessionAfterShellEnded(t *testing.T) {
	m := NewSessionManager(t.TempDir(), 2, false)
	sess, err := m.Create(CreateSessionRequest{ID: "ended"})
	if err != nil {
		t.Fatal(err)
	}
	if err := sess.WriteInput([]byte("exit\n")); err != nil {
		t.Fatal(err)
	}
	for end := time.Now().Add(10 * time.Second); sess.Snapshot().Status == "running"; {
		if time.Now().After(end) {
			t.Fatal("the shell did not end")
		}
		time.Sleep(10 * time.Millisecond)
	}
	if err := m.Delete("ended"); err != nil {
		t.Fatalf("delete after the shell ended: %v", err)
	}
	if m.ActiveCount() != 0 {
		t.Fatal("the session is still there")
	}
}
