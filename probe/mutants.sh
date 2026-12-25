#!/usr/bin/env bash
m() { cp "$2" /tmp/orig; python3 - "$2" "$3" "$4" <<'P' || { echo "MUTANT $1: NOT APPLIED"; return; }
import sys
f,a,b=sys.argv[1:]; s=open(f).read(); assert s.count(a)==1,(a,s.count(a)); open(f,"w").write(s.replace(a,b))
P
  if go test ./pkg/git > /tmp/out 2>&1; then echo "MUTANT $1: SURVIVED"; else echo "MUTANT $1: red | $(grep -E '^ +--- FAIL|build failed|declared and not used' /tmp/out | tr -s ' ' | tr '\n' ';' | cut -c1-400)"; fi
  cp /tmp/orig "$2"; }
S=pkg/git/service.go; E=pkg/git/external.go
m "control, no change" $S "return had, nil" "return had, nil "
m "never refused" $S "if !had {" "if !had && false {"
m "check error ignored" $S 'return "", false, fmt.Errorf("look for plan on branch %q: %w", branchName, hadErr)' 'had = true'
m "live copy not looked at" $S 'liveErr != nil || live {' 'liveErr != nil {'
m "history not looked at" $S "return had, nil" "return had && false, nil"
m "plan not in HEAD" $S "headErr != nil || !found {" "headErr != nil || (!found && false) {"
m "case not resolved" $S 'onDisk = s.resolveFilesystemCase(filepath.Join(onDisk, part))' 'onDisk = filepath.Join(onDisk, part)'
m "only the plan's own name" $S 's.planNames(rel)...)
	if err != nil {
		return false, fmt.Errorf("find committed' 's.planNames(rel)[:1]...)
	if err != nil {
		return false, fmt.Errorf("find committed'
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
m "simplified history" $E '"--no-follow", "--full-history", ' '"--no-follow", '
m "log.follow obeyed" $E '"--no-follow", ' ''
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
