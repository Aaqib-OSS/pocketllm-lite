package ui

import (
	"fmt"
	"sync"
	"time"
)

// Spinner renders an inline terminal spinner when r.Animated is true.
// In plain or non-TTY mode it is a no-op.
type Spinner struct {
	r      *Renderer
	label  string
	stopCh chan struct{}
	doneCh chan struct{}
	once   sync.Once
}

// StartSpinner starts a background spinner goroutine if r.Animated is true.
func (r *Renderer) StartSpinner(label string) *Spinner {
	s := &Spinner{
		r:     r,
		label: label,
	}
	if !r.Animated {
		return s
	}
	s.stopCh = make(chan struct{})
	s.doneCh = make(chan struct{})
	go s.loop()
	return s
}

func (s *Spinner) loop() {
	defer close(s.doneCh)
	frames := s.r.SpinnerFrames()
	if len(frames) == 0 {
		return
	}
	_, _ = fmt.Fprint(s.r.Writer, "\x1b[?25l")
	defer func() {
		_, _ = fmt.Fprint(s.r.Writer, "\r\x1b[2K\x1b[?25h")
	}()

	start := time.Now()
	idx := 0
	ticker := time.NewTicker(90 * time.Millisecond)
	defer ticker.Stop()

	draw := func() {
		elapsed := time.Since(start).Truncate(time.Second)
		mins := int(elapsed.Minutes())
		secs := int(elapsed.Seconds()) % 60
		timer := fmt.Sprintf("%d:%02d", mins, secs)
		frame := s.r.Color(ColorPurple, frames[idx%len(frames)])
		_, _ = fmt.Fprintf(s.r.Writer, "\r\x1b[2K %s %s %s", frame, s.label, s.r.Muted(timer))
		idx++
	}

	draw()
	for {
		select {
		case <-s.stopCh:
			return
		case <-ticker.C:
			draw()
		}
	}
}

// Stop stops the spinner and restores the cursor synchronously.
func (s *Spinner) Stop() {
	if s == nil || s.stopCh == nil {
		return
	}
	s.once.Do(func() {
		close(s.stopCh)
		<-s.doneCh
	})
}
