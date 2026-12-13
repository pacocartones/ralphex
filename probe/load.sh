#!/bin/bash
# runs inside the container: label copies hogs
source probe/lib.sh
echo "cpu.max: $(cat /sys/fs/cgroup/cpu.max 2>/dev/null) nproc=$(nproc)"
hogs=(); for _ in $(seq "$3"); do (while :; do :; done) & hogs+=($!); done
for b in old new; do
  pids=(); mkdir -p "/tmp/l-$b"
  for c in $(seq "$2"); do (cd pkg/executor && exec /w/bin/$b.test -test.run "$T" -test.count=10 -test.v) > "/tmp/l-$b/$c.log" 2>&1 & pids+=($!); done
  wait "${pids[@]}"; cat /tmp/l-$b/*.log > /tmp/$b.log; count "$1 $b" /tmp/$b.log
done
pids=(); mkdir -p /tmp/l-p
for c in $(seq "$2"); do (cd pkg/executor && PROBE_N=10 PROBE_LINES=5 exec /w/bin/instr.test -test.run '^TestProbeIdle$' -test.v) > "/tmp/l-p/$c.log" 2>&1 & pids+=($!); done
wait "${pids[@]}"; cat /tmp/l-p/*.log | grep '^PROBE' > /tmp/p.log
kill "${hogs[@]}" 2>/dev/null
python3 probe/summary.py "$1" /tmp/p.log 5
echo "first failure of the unmodified test with output x:"; grep -B4 -A10 'actual  : "x"$' /tmp/old.log | head -15
