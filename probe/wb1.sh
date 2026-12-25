#!/usr/bin/env bash
# each case runs the built binary with --worktree twice; prints the tasks that the second run started
export LC_ALL=C; TO=$(command -v timeout || command -v gtimeout || echo to); to() { shift; "$@"; }; T=$(mktemp -d); export HOME=$T/home; mkdir -p "$HOME/.config/ralphex"
go build -o "$T/ralphex" ./cmd/ralphex || exit 1
cat > "$T/claude" <<'P'
#!/usr/bin/env python3
import glob, json, os, re, signal, subprocess, sys, time
sys.stdin.read()
def say(t):
    print(json.dumps({"type": "content_block_delta", "delta": {"type": "text_delta", "text": t}}))
    print(json.dumps({"type": "result", "result": ""}), flush=True)
p = sorted(glob.glob("docs/plans/*.md") + glob.glob("specs/*.md"))
p = [x for x in p if not os.path.islink(x) and x.endswith(os.environ.get("ONLY", "")) and "[ ]" in open(x, newline="").read()]
if not p: say("<<<RALPHEX:ALL_TASKS_DONE>>>"); sys.exit()
s = open(p[0], newline="").read()
i = s.index("[ ]"); n = re.findall(r"### Task (\d+)", s[:i])[-1]
if n == os.environ.get("STOP_AT"):
    if os.environ.get("HOW") == "int": os.kill(int(os.environ["RPID"]) if "RPID" in os.environ else os.getppid(), signal.SIGINT); time.sleep(3); sys.exit(1)
    say("<<<RALPHEX:TASK_FAILED>>>"); sys.exit()
open(os.environ["RAN"], "a").write(n + " ")
s = s[:i] + "[x]" + s[i+3:]
q = p[0]
if os.environ.get("RENAME"):
    q = "docs/plans/20260512-f.md"
    if p[0] != q and not os.path.exists(q): subprocess.run(["git", "mv", p[0], q], check=True)
open(q, "w", newline="").write(s)
subprocess.run(["git", "commit", "-qam", "task " + n], check=True)
say("<<<RALPHEX:ALL_TASKS_DONE>>>" if "[ ]" not in s else "done")
P
chmod +x "$T/claude"
cfg() { printf 'claude_command = %s\niteration_delay_ms = 0\ntask_retry_count = 0\nexternal_review_tool = none\ncodex_enabled = false\n%s\n' "$T/claude" "$1" > "$HOME/.config/ralphex/config"; }
git config --global user.name t; git config --global user.email t@example.com; git config --global init.defaultBranch master
new() { cfg ""; unset STOP_AT HOW RENAME; WT=--worktree; XTRA=; R=$(mktemp -d); cd "$R"; git init -q; echo x > README.md; git add .; git commit -qm init; mkdir -p docs/plans specs; P=docs/plans/f.md; }
two='# P\n\n### Task 1: a\n- [ ] a\n\n### Task 2: b\n- [ ] b\n'
mk() { mkdir -p "${P%/*}"; printf "${1:-$two}" > "$P"; }
run() { export RAN=$T/ran; : > "$RAN"; "$TO" 25 "$T/ralphex" $WT $([ -n "$FULL" ] || echo --tasks-only) --no-color $XTRA "$P" < /dev/null > "$T/log" 2>&1; rc=$?; }
stop() { STOP_AT=$1 run; }
R=; PART=${1:-0} PARTS=${2:-1}; part() { [ $(($1 % PARTS)) = "$PART" ]; }
show() { printf '%s\ttasks run: %s| exit %s | %s | branches %s | worktrees %s\n' "$1" "$(cat "$RAN")" "$rc" "$(sed 's/\x1b\[[0-9;]*m//g' "$T/log" | grep -E '^error|already has this|no changes added|completed successfully|all tasks' | sed "s#$R#R#g; s#/private##g" | cut -c1-260 | sed 's/^\[[0-9: -]*\] //' | tr '\n' ';')" "$(git for-each-ref --format='%(refname:short)' refs/heads | tr '\n' ',')" "$(git worktree list | wc -l | tr -d ' ')"; }
old='# Old\n\n### Task 7: old\n- [ ] old\n'
c() { git add -A; git commit -qm "$1"; }
inwt() { git worktree add -q "$R-w" "$1" && (cd "$R-w" && eval "$2"); git worktree remove --force "$R-w"; }
three='# P\n\n### Task 1: a\n- [ ] a\n\n### Task 2: b\n- [ ] b\n\n### Task 3: c\n- [ ] c\n'
# an old plan, finished on branch f and never merged; master then gets a new plan of the same name
oldrun() { mk "$old"; run; rm -f $P; }
if part 0; then new; oldrun; mk; c new; run; show "A1 old untracked plan archived on f, new committed plan"
fi
if part 1; then new; mk "$old"; c old; run; git merge -q --squash f; c squashed; mk; c new; run; show "A2 old committed plan squash-merged, new committed plan"
fi
if part 2; then new; mk "$old"; c old; run; git merge -q f; mk; c new; run; show "A3 old plan merged, new committed plan"
fi
if part 3; then new; mk "$old"; c old; run; git merge -q f; mk "$old"; c again; run; show "A4 old plan merged, the same text committed again"
fi
if part 4; then new; mk "$old"; c old; run; git merge -q --squash f; c squashed; mk "$old"; c again; run; show "A5 old plan squash-merged, the same text committed again"
fi
if part 5; then new; P=docs/plans/2026-05-12-f.md; mk "$old"; run; rm $P; P=docs/plans/20260512-f.md; mk; c new; run; show "A6 old plan in the other date form, new committed plan"
fi
if part 6; then new; git branch f; mk; c new; run; show "A7 branch f without any plan, new committed plan"
fi
if part 7; then new; oldrun; mk; c new; XTRA=--branch=fresh; run; show "A8 as A1 with a new --branch"
fi
if part 8; then new; oldrun; mk; c new; git branch -qD f; run; show "A9 as A1 with the branch deleted"
fi
if part 9; then new; oldrun; mk; run; show "A10 as A1, the new plan not committed"
fi
if part 10; then new; WT=; mk "$old"; run; git checkout -q master; mk; c new; run; show "A11 as A1 without --worktree"
fi
if part 11; then new; mk "$old"; stop 7; rm $P; mk; c new; run; show "A12 old plan stopped before the end, new committed plan"
fi
if part 12; then new; mk; c p; run; show "B1 first run, committed"
fi
if part 13; then new; mk; run; show "B2 first run, untracked"
fi
if part 14; then new; mk; c p; stop 2; run; show "B3 committed, stopped, again"
fi
if part 15; then new; mk; stop 2; run; show "B4 untracked, stopped, again"
fi
if part 16; then new; mk; c p; run; run; show "B5 committed, finished, again"
fi
if part 17; then new; mk; run; c late; run; show "B6 untracked, finished, then committed on master, again"
fi
if part 18; then new; P=docs/plans/2026-05-12-f.md; mk; c p; export RENAME=1; run; run; show "B7 committed, renamed to the other date form by the run, finished, again"
fi
if part 19; then new; P=docs/plans/2026-05-12-f.md; mk; c p; export RENAME=1; stop 2; run; show "B8 committed, renamed by the run, stopped, again"
fi
if part 20; then new; P=docs/plans/2026-05-12-f.md; mk; c p; run; git mv $P docs/plans/20260512-f.md; c mv; P=docs/plans/20260512-f.md; run; show "B9 finished, renamed on master to the other date form, again"
fi
if part 21; then new; mk; c p; XTRA=--branch=other; run; run; show "B10 with --branch, finished, again"
fi
if part 22; then new; mk; c p; run; echo y > y; c y; inwt f 'git merge -q -m m master'; run; show "B11 finished, master merged into the branch, again"
fi
if part 23; then new; mk; c p; run; echo y > y; c y; inwt f 'git rebase -q master'; run; show "B12 finished, branch rebased, again"
fi
if part 24; then new; mk; c p; run; inwt f 'git reset -q --soft master; git commit -qm one'; run; show "B13 finished, branch squashed to one commit, again"
fi
if part 25; then new; git checkout -q -b side; echo s > s; c s; git checkout -q master; mk; c p; run; inwt f 'git merge -q -m m side'; run; show "B14 finished, a branch without the plan merged into it, again"
fi
if part 26; then new; mk; c p; run; git show f:docs/plans/completed/f.md > $P; c ticked; run; show "B15 finished, ticked copy committed on master, again"
fi
if part 27; then new; mk; c p; run; mk "$three"; c edit; run; show "B16 finished, task 3 added and committed on master, again"
fi
if part 28; then new; mk; c p; run; printf '\nnote\n' >> $P; c typo; run; show "B17 finished, only a note added and committed on master, again"
fi
if part 29; then new; mk; c p; stop 2; mk "$three"; c edit; run; show "B18 stopped, task 3 added and committed on master, again"
fi
if part 30; then new; git branch f; mk; c p; inwt f 'git merge -q master'; run; run; show "B19 branch made before the plan, master merged into it, finished, again"
fi
if part 31; then new; mk; c p; run; inwt f 'git rm -q docs/plans/completed/f.md; git commit -qm rm'; run; show "B20 finished, archive deleted on the branch, again"
fi
if part 32; then new; cfg "move_plan_on_completion = false"; mk; c p; run; run; show "B21 finished, archive off, again"
fi
if part 33; then new; git config core.autocrlf true; mk '# P\r\n\r\n### Task 1: a\r\n- [ ] a\r\n\r\n### Task 2: b\r\n- [ ] b\r\n'; c p; run; run; show "B22 CRLF plan with autocrlf, finished, again"
fi
if part 34; then new; mk; run; git config core.autocrlf true; rm $P; mk '# P\r\n\r\n### Task 1: a\r\n- [ ] a\r\n\r\n### Task 2: b\r\n- [ ] b\r\n'; c p; run; show "B23 finished from LF, committed later as CRLF with autocrlf, again"
fi
if part 35; then new; P=specs/f.md; mk; P=docs/plans/f.md; ln -s ../../specs/f.md $P; c p; run; run; show "B24 plan is a link inside the repository, finished, again"
fi
if part 36; then new; mkdir -p real; rmdir docs/plans; ln -s ../real docs/plans; mk; c p; run; run; show "B25 plans directory is a link, finished, again"
fi
if part 37; then new; P='docs/plans/añadir :(x)*.md'; mk; c p; XTRA=--branch=q; run; run; show "B26 name with accent, space, colon and star, finished, again"
fi
if part 38; then new; P=$(printf 'docs/plans/an\314\203o.md'); mk; c p; XTRA=--branch=q; run; run; show "B27 decomposed accent, finished, again"
fi
if part 39; then new; git config log.follow true; git config log.showSignature true; mk; c p; run; run; show "B28 log.follow and log.showSignature set, finished, again"
fi
if part 40; then new; mk; c p; run; export GIT_LITERAL_PATHSPECS=1; run; unset GIT_LITERAL_PATHSPECS; show "B29 GIT_LITERAL_PATHSPECS=1, finished, again"
fi
if part 41; then new; mk; c p; run; O=$R; R=$(mktemp -d); git clone -q --depth 1 "file://$O" "$R"; cd "$R"; git fetch -q --depth 1 origin f:f; run; show "B30 shallow clone with the finished branch, again"
fi
if part 42; then new; mk; c p; O=$R; R=$(mktemp -d); git clone -q --depth 1 "file://$O" "$R"; cd "$R"; run; git -C "$O" commit -q --allow-empty -m 3; git fetch -q --depth 1; git reset -q --hard origin/master; run; show "B31 finished in a shallow clone, fetched again with depth 1, again"
fi
if part 53; then new; git checkout -q -b side; echo s > s; c s; git checkout -q master; mk; c p; run; inwt side 'git merge -q -m m f; git branch -f f'; run; show "B36 finished, merged into a branch without the plan, f moved there, again"
fi
if part 54; then new; mk; run; inwt f 'git reset -q --soft master; git commit -qm one'; c late; run; show "B37 untracked, finished, branch squashed, then committed on master, again"
fi
if part 55; then new; mkdir -p docs/plans/completed; printf "${old//\[ \]/[x]}" > docs/plans/completed/f.md; mk; c p; git branch f; inwt f 'git rm -q docs/plans/f.md; git commit -qm drop'; run; show "B38 old plan archived on master, new one committed, the branch deleted the new one"
fi
if part 56; then new; mk; run; c late; git merge -q -m m f; run; show "B39 untracked, finished, committed on master, branch merged, again"
fi
if part 57; then new; mk; c p; run; FULL=1 run; show "B40 committed, finished, again in full mode"; grep -c "review" "$T/log"
fi
if part 58; then new; mk; run; P=Docs/Plans/f.md; if [ -e $P ]; then run; show "M6 untracked, finished, directory in another case, again"; fi
fi
if part 59; then new; mkdir -p docs/plans/completed; printf '# Old\n\n### Task 7: old\n- [x] old\n' > docs/plans/completed/f.md; mk; c p; stop 1; run; show "B41 older plan archived on master, new one committed, stopped before a tick, again"
fi
hist() { for i in 1 2 3 4 5; do echo $i > README.md; mkdir -p docs/plans; echo $i > docs/plans/o.txt; c $i; done; git config uploadpack.allowFilter true; git config uploadpack.allowAnySHA1InWant true; O=$R; R=$(mktemp -d); git clone -q --filter=$1 "file://$O" "$R"; cd "$R"; }
if part 43; then for f in tree:0 blob:none; do new; mk; c p; hist $f; run; mv "$O" "$O.gone"; run; show "B32 clone with --filter=$f, remote gone, finished, again"; done
fi
if part 44; then new; mk; c p; run; mk "$old"; git add $P; git commit -qm new; git config --unset user.name; run; show "B33 finished, replaced by another plan and committed, again"
fi
if part 45; then new; cfg "move_plan_on_completion = false"; mk; c p; run; mk "$old"; c new; run; show "B34 finished, archive off, another plan committed under the name, again"
fi
if part 46; then new; mk; c p; run; O=$R; R=$(mktemp -d); git clone -q "file://$O" "$R"; cd "$R"; run; show "B35 finished branch only on origin, again"
fi
if part 47; then new; mk; c p; XTRA=--branch=s; run; P=docs/plans/z.md; mk "$old"; c z; export ONLY=z.md; run; unset ONLY; show "C1 second committed plan on the same --branch"
fi
D=Docs/Plans/f.md
if part 48; then new; mk; c p; run; P=$D; if [ -e $P ]; then run; show "M1 directory in another case, same plan finished, again"; fi
fi
if part 49; then new; mk; c p; P=$D; if [ -e $P ]; then stop 2; run; show "M2 directory in another case both times, stopped, again"; fi
fi
if part 50; then new; oldrun; mk; c new; P=$D; if [ -e $P ]; then run; show "M3 as A1, directory in another case"; fi
fi
if part 51; then new; mk; c p; run; P=docs/plans/F.md; if [ -e $P ]; then XTRA=--branch=f; run; show "M4 file in another case, finished, again"; fi
fi
if part 52; then new; oldrun; mk; c new; cd ..; X=$(basename "$R"); U=$(echo "$X" | tr a-z A-Z); if [ "$X" != "$U" ] && [ -d "$U" ]; then cd "$U"; run; show "M5 as A1, repository directory in another case"; fi; cd "$R"
fi
two2="${two//Task 2: b/Task 2: changed}"
if part 60; then new; mk; c p; run; git merge -q --no-ff -m m f; git revert -m 1 --no-edit HEAD > /dev/null; run; show "R1 finished, branch merged and the merge reverted, again"
fi
if part 61; then new; mk; c p; mk "$two2"; run; git checkout -q -- $P; run; show "R2 uncommitted edit finished on the branch, edit discarded, again"
fi
if part 62; then new; mk; c p; run; printf '\nnote\n' >> $P; c note; run; show "R3a note on master, refused"; git checkout -q f; P=; FULL=1; XTRA=--review; run; show "R3b --worktree --review on that branch"; tail -5 "$T/log"; FULL=
fi
if part 63; then new; oldrun; mk; c new; mv docs d; mv d Docs; if [ -e docs ]; then P=Docs/plans/f.md; git status --short; run; show "M7 as A1, the directory has another case on disk than in git"; fi
fi
if part 64; then new; git config log.showRoot false; git config log.diffMerges off; git config diff.renames false; mk; c p; run; run; show "R4 log.showRoot, log.diffMerges and diff.renames off, finished, again"
fi
if part 65; then new; mkdir -p .git/hooks; printf '#!/bin/sh\nfor f in docs/plans/*.md; do [ -f "$f" ] && { echo "" >> "$f"; git add "$f"; }; done; exit 0\n' > .git/hooks/pre-commit; chmod +x .git/hooks/pre-commit; mk; c p; run; run; show "R5 a hook that rewrites the plan in each commit, finished, again"
fi
exit 0
