#!/usr/bin/env bash
m() { cp "$2" /tmp/orig; python3 - "$2" "$3" "$4" <<'P' || { echo "MUTANT $1: NOT APPLIED"; return; }
import sys
f,a,b=sys.argv[1:]; s=open(f).read(); assert s.count(a)==1,(a,s.count(a)); open(f,"w").write(s.replace(a,b))
P
  if go test ./pkg/git ./cmd/ralphex > /tmp/out 2>&1; then echo "MUTANT $1: SURVIVED"; else echo "MUTANT $1: red | $(grep -E '^ +--- FAIL|build failed|declared and not used' /tmp/out | tr -s ' ' | tr '\n' ';' | cut -c1-400)"; fi
  cp /tmp/orig "$2"; }
S=pkg/git/service.go; M=cmd/ralphex/main.go
m "control, no change" $M "planPath = archivedPlan" "planPath = archivedPlan "
m "path from the request" $M "planPath = archivedPlan" 'planPath = filepath.Join(filepath.Dir(req.PlanFile), "completed", filepath.Base(req.PlanFile))'
m "already archived under the other date form" $S "return sourceFile, altDestPath, true" "return sourceFile, destPath, true"
m "moved without a commit" $S "return destPath, true, nil" "return planFile, true, nil"
m "moved and committed" $S 'moved plan to %s\n", destPath)
	return destPath, false, nil' 'moved plan to %s\n", destPath)
	return planFile, false, nil'
m "already archived" $S 'if done {
		return destPath, false, nil' 'if done {
		return planFile, false, nil'
m "path kept on error" $M 'return "", fmt.Errorf("move %s: %w"' 'return "x", fmt.Errorf("move %s: %w"'
