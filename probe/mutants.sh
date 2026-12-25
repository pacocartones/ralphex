#!/usr/bin/env bash
PART=${1:-0} PARTS=${2:-1} N=0
m() { N=$((N+1)); [ $((N % PARTS)) = "$PART" ] || return 0; cp "$2" /tmp/orig; python3 - "$2" "$3" "$4" <<'P' || { echo "MUTANT $1: NOT APPLIED"; return; }
import sys
f,a,b=sys.argv[1:]; s=open(f).read(); assert s.count(a)==1,(a,s.count(a)); open(f,"w").write(s.replace(a,b))
P
  if go test ./pkg/git > /tmp/out 2>&1; then echo "MUTANT $1: SURVIVED"; else echo "MUTANT $1: red | $(grep -E '^ +--- FAIL|build failed|declared and not used' /tmp/out | tr -s ' ' | tr '\n' ';' | cut -c1-400)"; fi
  cp /tmp/orig "$2"; }
S=pkg/git/service.go; E=pkg/git/external.go
m "control, no change" $S "if !same {" "if !same  {"
m "never refused" $S "if !same {" "if !same && false {"
m "live copy not looked at" $S 'liveErr != nil || live {' 'liveErr != nil || (live && false) {'
m "live error ignored" $S 'liveErr != nil || live {' 'live {'
m "archive not looked at" $S 'err != nil || !archived {' 'err != nil || (!archived && false) {'
m "archive error ignored" $S 'if err != nil || !archived {
		return err' 'if !archived {
		return nil'
m "history not looked at" $S "if !same {" "if !same || true {"
m "history error ignored" $S 'return fmt.Errorf("compare plan with branch %q: %w", branch, err)' 'return nil'
m "new branch checked too" $S '	if !s.repo.branchExists(branch) {' '	if !s.repo.branchExists(branch) && false {'
m "uncommitted plan checked too" $S '	if !planHasChanges {' '	if !planHasChanges || true {'
m "case not resolved (macOS only)" $S 'onDisk = s.resolveFilesystemCase(filepath.Join(onDisk, part))' 'onDisk = filepath.Join(onDisk, part)'
m "only the plan's own name" $S 's.planNames(rel)...)
	if err != nil {
		return fmt.Errorf("compare' 's.planNames(rel)[:1]...)
	if err != nil {
		return fmt.Errorf("compare'
m "whole history" $E 'rev, "^HEAD", "--")
	for _, path := range paths {
		args = append(args, ":(literal)"+path)
	}
	out, err := e.run(args...)
	if err != nil {
		return false' 'rev, "--")
	for _, path := range paths {
		args = append(args, ":(literal)"+path)
	}
	out, err := e.run(args...)
	if err != nil {
		return false'
m "any text" $E '"--find-object="+object, ' ''
m "any path" $E 'args = append(args, "log",' 'paths = nil
	args = append(args, "log",'
m "path is a pattern" $E ':(literal)"+path)
	}
	out, err := e.run(args...)
	if err != nil {
		return false' '"+path)
	}
	out, err := e.run(args...)
	if err != nil {
		return false'
m "live copy, own name only" $S 'live, liveErr := s.planAt(ref, rel)' 'live, liveErr := s.repo.fileAt(ref, filepath.ToSlash(rel))'
