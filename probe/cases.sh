#!/usr/bin/env bash
# each case runs the built binary; the stub agent runs $ARCHIVE after it ticked the last task
export LC_ALL=C; TO=$(command -v timeout || command -v gtimeout || echo to); to() { shift; "$@"; }; T=$(mktemp -d); export HOME=$T/home; mkdir -p "$HOME/.config/ralphex"
go build -o "$T/ralphex" ./cmd/ralphex || exit 1
cat > "$T/claude" <<'P'
#!/usr/bin/env python3
import glob, json, os, re, subprocess, sys
sys.stdin.read()
def say(t):
    print(json.dumps({"type": "content_block_delta", "delta": {"type": "text_delta", "text": t}}))
    print(json.dumps({"type": "result", "result": ""}), flush=True)
p = [x for x in sorted(glob.glob("docs/plans/*.md")) if "[ ]" in open(x).read()]
if not p: say("<<<RALPHEX:ALL_TASKS_DONE>>>"); sys.exit()
s = open(p[0]).read()
n = re.findall(r"### Task (\d+)", s[:s.index("[ ]")])[-1]
open(os.environ["RAN"], "a").write(n + " ")
s = s.replace("[ ]", "[x]", 1); open(p[0], "w").write(s)
last = "[ ]" not in s
if not (last and os.environ.get("NOTICK")): subprocess.run(["git", "commit", "-qam", "task " + n])
if last and os.environ.get("ARCHIVE"): subprocess.run(["bash", "-ec", os.environ["ARCHIVE"]], stdout=2)
say("<<<RALPHEX:ALL_TASKS_DONE>>>" if last else "done")
P
chmod +x "$T/claude"
cfg() { printf 'claude_command = %s\niteration_delay_ms = 0\ntask_retry_count = 0\nexternal_review_tool = none\ncodex_enabled = false\n%s\n' "$T/claude" "$1" > "$HOME/.config/ralphex/config"; }
git config --global user.name t; git config --global user.email t@example.com; git config --global init.defaultBranch master
D=docs/plans/2026-05-12-f.md; A=docs/plans/completed; DA=$A/2026-05-12-f.md; CA=$A/20260512-f.md
new() { cfg ""; unset ARCHIVE NOTICK; WT=--worktree; FULL=; R=$(mktemp -d); cd "$R"; R=$(pwd -P); git init -q; echo x > README.md; git add .; git commit -qm init; mkdir -p docs/plans; P=$D; }
mk() { printf '# P\n\n### Task 1: a\n- [ ] a\n\n### Task 2: b\n- [ ] b\n' > "$P"; git add -A; if [ "$1" = untracked ]; then git reset -q; else git commit -qm plan; fi; }
run() { export RAN=$T/ran; : > "$RAN"; "$TO" 25 "$T/ralphex" $WT $([ -n "$FULL" ] || echo --tasks-only) --no-color "$P" < /dev/null > "$T/log" 2>&1; rc=$?; }
clean() { sed 's/\x1b\[[0-9;]*m//g' "$T/log" | sed "s#$R#R#g; s#/private##g"; }
show() {
  w=.ralphex/worktrees/f; k=gone; if [ -d $w ]; then k=kept; fi
  b=$(git ls-tree -r --name-only f 2>/dev/null | grep plans/ | tr '\n' ' ')
  a=no; for f in $w/$DA $w/$CA $DA $CA; do [ -f "$f" ] && ! grep -q '\[ \]' "$f" && grep -q '# P' "$f" && a="on disk"; done
  for f in $DA $CA; do git show "f:$f" 2>/dev/null | grep -q '\[x\] b' && a="on the branch"; done
  printf '%s\ttasks %s| exit %s | worktree %s | plans on branch: %s| finished archive: %s |%s\n' "$1" "$(cat "$RAN")" "$rc" "$k" "$b" "$a" "$(clean | grep -E '^  plan: |^  plan moved|^  plan archive did|^error|failed to move' | cut -c1-200 | tr '\n' ';')"; }
old() { mkdir -p $A; printf '# Old\n- [x] o\n' > "$DA"; }
new; mk; run; show "01 the run leaves the plan alone"
run; show "02 01, run again"
new; mk; export ARCHIVE="mkdir -p $A; mv $D $DA"; run; show "03 mv"
run; show "04 03, run again"
new; mk untracked; export ARCHIVE="mkdir -p $A; mv $D $DA"; run; show "05 mv, plan untracked on master"
new; mk; export NOTICK=1 ARCHIVE="mkdir -p $A; mv $D $DA"; run; show "06 mv, last tick not committed"
new; mk; export ARCHIVE="mkdir -p $A; git mv $D $DA"; run; show "07 git mv, not committed"
new; mk; export ARCHIVE="mkdir -p $A; mv $D $DA; git commit -qam x"; run; show "08 mv, commit -am"
new; mk; export ARCHIVE="mkdir -p $A; mv $D $DA; git add $DA; git commit -qm x"; run; show "09 mv, only the copy committed"
new; mk; export ARCHIVE="mkdir -p $A; git mv $D $DA; git commit -qm x"; run; show "10 git mv, committed"
unset ARCHIVE; run; show "11 10, run again"
new; mk; export ARCHIVE="mkdir -p $A; git mv $D $DA; git commit -qm x; echo note >> $DA"; run; show "12 committed, then edited"
new; mk; export ARCHIVE="mkdir -p $A; mv $D $CA"; run; show "13 renamed, mv"
new; mk; export ARCHIVE="mkdir -p $A; mv $D $CA; git commit -qam x"; run; show "14 renamed, mv, commit -am"
new; mk; export ARCHIVE="mkdir -p $A; git mv $D $CA; git commit -qm x"; run; show "15 renamed, committed"
new; old; mk; export ARCHIVE="mv $D $CA"; run; show "16 renamed, mv, earlier plan archived"
new; old; mk; export ARCHIVE="mv $D $CA; git commit -qam x"; run; show "17 renamed, mv, commit -am, earlier plan archived"
new; old; mk; export ARCHIVE="git mv $D $CA; git commit -qm x"; run; show "18 renamed, committed, earlier plan archived"
new; echo completed/ > .gitignore; mk; export ARCHIVE="mkdir -p $A; mv $D $DA; git commit -qam x"; run; show "19 completed ignored, mv, commit -am"
new; echo completed/ > .gitignore; mk; export ARCHIVE="mkdir -p $A; mv $D $DA; git add -f $DA; git commit -qam x"; run; show "20 completed ignored, committed with add -f"
new; echo completed/ > .gitignore; old; git add -f "$DA"; mk; export ARCHIVE="mv $D $CA; git commit -qam x"; run; show "21 completed ignored, earlier plan tracked there, renamed, mv, commit -am"
new; cfg "move_plan_on_completion = false"; mk; export ARCHIVE="mkdir -p $A; mv $D $DA"; run; show "22 archive off, mv"
new; mk; export ARCHIVE="mkdir -p $A; mv $D $DA; echo x > other.txt"; run; show "23 mv, another new file"
new; mk; export ARCHIVE="mkdir -p $A; git mv $D $DA; git commit -qm x; echo x > other.txt"; run; show "24 committed, another new file"
new; mk; export ARCHIVE="mkdir -p $A; git mv $D $DA; git commit -qm x; echo x > $A/other.md"; run; show "25 committed, another new file in completed"
new; mk; FULL=1; export ARCHIVE="mkdir -p $A; mv $D $DA"; run; show "26 full mode, mv"
new; mk; FULL=1; export ARCHIVE="mkdir -p $A; git mv $D $DA; git commit -qm x"; run; show "27 full mode, committed"
new; WT=; mk; export ARCHIVE="mkdir -p $A; mv $D $DA"; run; show "28 in place, mv"
new; WT=; mk; export ARCHIVE="mkdir -p $A; git mv $D $DA; git commit -qm x"; run; show "29 in place, committed"
new; old; mk; export ARCHIVE="mv $D $A/f-2.md; git commit -qam x"; run; show "30 moved to a name of its own, commit -am, earlier plan archived"
new; mk; export ARCHIVE="git mv $D docs/plans/20260512-f.md; git commit -qm r; mkdir -p $A; mv docs/plans/20260512-f.md $CA; git add $CA; git commit -qm x"; run; show "31 renamed and committed, then only the copy committed"
new; mk; export ARCHIVE="mkdir -p $A; git mv $D $DA; git commit -qm x; echo x > docs/plans/next.md"; run; show "32 committed, another new file in docs/plans"
exit 0
