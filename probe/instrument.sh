#!/bin/bash
# adds timestamps around the claude idle timer; behaviour unchanged unless PROBE_LOSE=1
set -e
cp probe/instr_test.go.txt pkg/executor/idle_probe_test.go
cat > pkg/executor/idle_probe.go <<'G'
package executor

import (
	"os"
	"sync/atomic"
	"time"
)

type probeTouch struct {
	before, after time.Time
	active        bool // what Timer.Reset returned: false = the timer had already expired
}

var (
	probeArmed   time.Time
	probeTouches []probeTouch
	probeFired   atomic.Pointer[time.Time]
	probeLose    = os.Getenv("PROBE_LOSE") == "1"
)

func probeReset(timer *time.Timer, d time.Duration) {
	b := time.Now()
	active := true
	if !probeLose {
		active = timer.Reset(d)
	}
	probeTouches = append(probeTouches, probeTouch{b, time.Now(), active})
}

func probeFire() { n := time.Now(); probeFired.Store(&n) }
G
sed -i 's|timer := time.AfterFunc(e.IdleTimeout, idleCancel)|probeArmed = time.Now(); timer := time.AfterFunc(e.IdleTimeout, func() { probeFire(); idleCancel() })|; s|idleTouch = func() { timer.Reset(e.IdleTimeout) }|idleTouch = func() { probeReset(timer, e.IdleTimeout) }|' pkg/executor/executor.go
git diff pkg/executor/executor.go | grep '^[+-]'
