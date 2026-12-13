#!/bin/bash
# helpers: count runs of one test binary, and freeze a process from outside
T='^TestClaudeExecutor_Run_IdleTimeoutNotFiredOnContinuousOutput$'
count() { # label log
  echo "RESULT $1: pass=$(grep -c '^--- PASS' "$2") fail=$(grep -c '^--- FAIL' "$2") outputs: $(grep -h 'actual  :' "$2" | sort | uniq -c | tr -s ' ' | tr '\n' ';') panics=$(grep -c '^panic:' "$2")"
}
freeze() { # pid stop-seconds run-seconds
  while kill -0 "$1" 2>/dev/null; do
    sleep "$3"; kill -STOP "$1" 2>/dev/null || break
    sleep "$2"; kill -CONT "$1" 2>/dev/null || break
  done
}
frozen() { # label binary stop n
  (cd pkg/executor && exec "$2" -test.run "$T" -test.count="$4" -test.v) > "$1.log" 2>&1 &
  local p=$!
  freeze "$p" "$3" 0.07 &
  wait "$p" || true; count "$1" "$1.log"
}
