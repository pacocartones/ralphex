package executor

import (
	"context"
	"fmt"
	"io"
	"os"
	"strconv"
	"testing"
	"time"

	"github.com/umputun/ralphex/pkg/executor/mocks"
)

// TestProbeIdle repeats the scenario of the continuous-output test with timestamps. It asserts nothing.
func TestProbeIdle(t *testing.T) {
	n, _ := strconv.Atoi(os.Getenv("PROBE_N"))
	for i := range n {
		pr, pw := io.Pipe()
		var wrote [6]time.Time // when the writer is about to write line k (index 5: after the last sleep)
		done := make(chan struct{})
		mock := &mocks.CommandRunnerMock{
			RunFunc: func(_ context.Context, _ string, _ ...string) (io.Reader, func() error, error) {
				go func() {
					defer close(done)
					defer pw.Close()
					for k := range 5 {
						wrote[k] = time.Now()
						fmt.Fprintln(pw, `{"type":"content_block_delta","delta":{"type":"text_delta","text":"x"}}`)
						time.Sleep(30 * time.Millisecond)
					}
					wrote[5] = time.Now()
				}()
				return pr, func() error { return nil }, nil
			},
		}
		var handled []time.Time
		e := &ClaudeExecutor{cmdRunner: mock, IdleTimeout: 200 * time.Millisecond,
			OutputHandler: func(string) { handled = append(handled, time.Now()) }}
		res := e.Run(context.Background(), "p")
		pr.Close()
		<-done
		k := len(handled)
		maxGap := time.Duration(0)
		for j := range k {
			maxGap = max(maxGap, wrote[j+1].Sub(handled[j]))
		}
		if k == 0 {
			fmt.Printf("PROBE i=%d out=%q idle=%v err=%v no-line-handled\n", i, res.Output, res.IdleTimedOut, res.Error)
			continue
		}
		fmt.Printf("PROBE i=%d out=%q idle=%v err=%v last-gap-ms=%d max-gap-ms=%d\n", i, res.Output, res.IdleTimedOut,
			res.Error, wrote[k].Sub(handled[k-1]).Milliseconds(), maxGap.Milliseconds())
	}
}
