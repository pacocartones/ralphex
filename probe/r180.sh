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
S=docs/archive
linked() { new; mkdir -p $S; echo k > $S/keep.txt; ln -s ../archive $A; mk; }
linked; run; show "40 completed is a link to a directory, the run leaves the plan alone"
linked; export ARCHIVE="git mv $D $S/; git commit -qm x"; run; show "41 completed is a link, committed"
linked; export ARCHIVE="mv $D $DA"; run; show "42 completed is a link, mv"
linked; export ARCHIVE="mv $D $DA; git commit -qam x"; run; show "43 completed is a link, mv, commit -am"
linked; export ARCHIVE="git mv $D $S/; git commit -qm x; echo x > $S/other.md"; run; show "44 completed is a link, committed, another new file there"
new; printf 'a\r\nb\r\n' > crlf.txt; mkdir -p $A; printf '# Q\r\n- [x] q\r\n' > $A/q.md; git add .; git commit -qm crlf; echo '* text=auto' > .gitattributes; mk; export ARCHIVE="git mv $D $DA; git commit -qm x"; run; show "45 committed, an earlier plan with CRLF in git and text=auto"
new; echo .DS_Store > .gitignore; mk; export ARCHIVE="mkdir -p $A; git mv $D $DA; git commit -qm x; echo x > $A/.DS_Store"; run; show "46 committed, an ignored file in completed"
new; mk; export ARCHIVE="mkdir -p $A; git checkout -q -b g; git mv $D $DA; git commit -qm x"; run; show "47 committed on another branch"; echo "   on g: $(git ls-tree -r --name-only g | tr '\n' ' ')"
new; mk; export ARCHIVE="mkdir -p $A; cp $D $DA; git add $DA; git commit -qm x"; run; show "48 copied and committed, the old one stays"
adv() { W=.ralphex/worktrees/f; echo "   printed: $(clean | grep -A3 '^worktree kept' | tr '\n' ' ')"; }
new; mk; export ARCHIVE="mkdir -p $A; mv $D $DA"; run; adv; git worktree remove $W; echo "   remove: exit $?"; git worktree remove --force $W; echo "   remove --force: exit $?"; unset ARCHIVE; run; show "49 mv, kept worktree removed with --force, run again"
new; mk; export ARCHIVE="mkdir -p $A; mv $D $DA"; run; adv; git -C $W add docs; git -C $W commit -qm archive; git worktree remove $W; echo "   commit in it, then remove: exit $?"; unset ARCHIVE; run; show "50 mv, archive committed in the kept worktree, removed, run again"
new; mk; export ARCHIVE="mkdir -p $A; mv $D $DA; git commit -qam x"; run; adv; git worktree remove --force $W; unset ARCHIVE; run; show "51 mv, commit -am, worktree removed with --force, run again"
if command -v hg > /dev/null; then
  printf '[ui]\nusername = t\n' > "$HOME/.hgrc"
  hgrepo() { new; cfg "vcs_command = $HG2GIT"; WT=; rm -rf .git; hg init; printf 'syntax: regexp\n^\\.ralphex/\n' > .hgignore; printf '# P\n\n### Task 1: a\n- [ ] a\n' > $D; hg add -q; hg commit -qm init; hg phase -p; export NOTICK=1; }
  hgshow() { echo "$1 | exit $rc | $(clean | grep -iE '^  plan|warn|^error|already in' | tr '\n' ';') | hg status: $(hg status | tr '\n' ';')"; }
  hgrepo; export ARCHIVE="mkdir -p $A; mv $D $DA"; run; hgshow "60 hg in place, mv"
  hgrepo; export ARCHIVE="mkdir -p $A; hg mv -q $D $DA; hg commit -qm x"; run; hgshow "61 hg in place, committed"
  tail -5 "$T/log"
fi
exit 0
