#!/usr/bin/env bash
S=pkg/git/service.go
m() { cp "$S" /tmp/orig; python3 - "$S" "$2" "$3" <<'P' || { echo "MUTANT $1: NOT APPLIED"; return; }
import sys
f,a,b=sys.argv[1:]; s=open(f).read(); assert s.count(a)==1,(a,s.count(a)); open(f,"w").write(s.replace(a,b))
P
  if go test ./pkg/git -run 'MovePlanToCompleted' > /tmp/out 2>&1; then echo "MUTANT $1: SURVIVED"; else echo "MUTANT $1: red | $(grep -E '^ +--- FAIL|build failed|declared and not used' /tmp/out | tr -s ' ' | tr '\n' ';' | cut -c1-500)"; fi
  cp /tmp/orig "$S"; }
C="return destPath, !s.archiveCommitted(planFile, destPath), nil"
m "control, no change" "$C" "return destPath,  !s.archiveCommitted(planFile, destPath), nil"
m "always committed" "$C" "return destPath, !s.archiveCommitted(planFile, destPath) && false, nil"
m "never committed" "$C" "return destPath, !s.archiveCommitted(planFile, destPath) || true, nil"
I="	if err != nil || changed {
		return false
	}
	// git status"
m "status error ignored" "$I" "${I/err != nil || changed/changed}"
m "status not looked at" "$I" "${I/err != nil || changed/err != nil || changed != changed}"
m "ignore error ignored" "return err == nil && !ignored" "return !ignored"
m "ignore not looked at" "return err == nil && !ignored" "return err == nil"
m "own name only" "append(s.planNames(archived), planFile)..." "archived, planFile"
m "old name left out" "append(s.planNames(archived), planFile)..." "s.planNames(archived)..."
