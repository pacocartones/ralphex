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
if os.environ.get("RENAME") and not ("completed" in os.environ["RENAME"] and "[ ]" in s):
    q = os.environ["RENAME"]
    if p[0] != q and not os.path.exists(q):
        os.makedirs(os.path.dirname(q), exist_ok=True)
        if subprocess.run(["git", "mv", p[0], q], stderr=subprocess.DEVNULL).returncode: os.rename(p[0], q)
open(q, "w", newline="").write(s)
subprocess.run(["git", "commit", "-qam", "task " + n])
say("<<<RALPHEX:ALL_TASKS_DONE>>>" if "[ ]" not in s else "done")
P
chmod +x "$T/claude"
cfg() { printf 'claude_command = %s\niteration_delay_ms = 0\ntask_retry_count = 0\nexternal_review_tool = none\ncodex_enabled = false\n%s\n' "$T/claude" "$1" > "$HOME/.config/ralphex/config"; }
git config --global user.name t; git config --global user.email t@example.com; git config --global init.defaultBranch master
new() { cfg ""; unset STOP_AT HOW RENAME; WT=--worktree; XTRA=; R=$(mktemp -d); cd "$R"; git init -q; echo x > README.md; git add .; git commit -qm init; mkdir -p docs/plans specs; P=docs/plans/f.md; }
two='# P\n\n### Task 1: a\n- [ ] a\n\n### Task 2: b\n- [ ] b\n'
mk() { mkdir -p "${P%/*}"; printf "${1:-$two}" > "$P"; }
run() { export RAN=$T/ran; : > "$RAN"; "$TO" 25 "$T/ralphex" $WT --tasks-only --no-color $XTRA "$P" < /dev/null > "$T/log" 2>&1; rc=$?; }
stop() { STOP_AT=$1 run; }

show() { s=$(sed 's/\x1b\[[0-9;]*m//g' "$T/log" | sed -n '/^completed in/,$p' | grep '^  plan: ' | sed "s#$R#R#g; s#/private##g"); f=$(echo "$s" | sed 's/^  plan: //; s/ (committed.*//')
  if [ -e "$f" ] || git cat-file -e "f:$f" 2>/dev/null; then e="names a file"; else e="NO SUCH FILE"; fi
  printf '%s\ttasks run: %s| exit %s |%s | %s | old plan there: %s\n' "$1" "$(cat "$RAN")" "$rc" "$s" "$e" "$(grep -q 'Task 7' "$f" 2>/dev/null || git show "f:$f" 2>/dev/null | grep -q 'Task 7' && echo yes || echo no)"; }
D=docs/plans/2026-05-12-f.md; C=docs/plans/20260512-f.md; A=docs/plans/completed
old='# Old\n\n### Task 7: old\n- [x] old\n'
stale() { mkdir -p $A; printf "$old" > "$A/$1"; git add -A; git commit -qm stale; }
for w in --worktree ""; do n=${w:-in place}
new; WT=$w; P=$D; mk; run; show "$n: not renamed"
new; WT=$w; P=$D; mk; export RENAME=$C; run; show "$n: dashed to compact"
new; WT=$w; P=$C; mk; export RENAME=$D; run; show "$n: compact to dashed"
new; WT=$w; P=$D; stale 2026-05-12-f.md; mk; export RENAME=$C; run; show "$n: renamed, an earlier plan archived under the old name"
new; WT=$w; P=$D; mk; export RENAME=$A/20260512-f.md; run; show "$n: the run renames and archives it itself"
new; WT=$w; P=$D; stale 2026-05-12-f.md; mk; export RENAME=$A/20260512-f.md; run; show "$n: the same, with an earlier plan archived under the old name"
new; WT=$w; cfg "move_plan_on_completion = false"; P=$D; mk; export RENAME=$C; run; show "$n: archive off, renamed"
new; WT=$w; P=$D; mk; git add -A; git commit -qm p; printf '#!/bin/sh\ngrep -q "move completed" "$1" && exit 1; exit 0\n' > .git/hooks/commit-msg; chmod +x .git/hooks/commit-msg; export RENAME=$C; run; show "$n: renamed, a hook refuses the archive commit"
done
new; WT=; git checkout -q -b f; echo docs/plans/ > .gitignore; git add -A; git commit -qm i; P=$D; mk; export RENAME=$C; run; show "in place: ignored plan, renamed"
new; WT=; git checkout -q -b f; P=$(mktemp -d)/2026-05-12-f.md; mk '# P\n\n### Task 1: a\n- [x] a\n'; run; show "in place: plan outside the repository"
for w in --worktree ""; do n=${w:-in place}
new; WT=$w; P=docs/plans/f.md; mk; git add -A; git commit -qm p; P=docs/plans/F.md; if [ -e $P ]; then XTRA=--branch=f; run; show "$n: file name typed in another case"; ls docs/plans/completed 2>/dev/null; git ls-tree -r --name-only f docs/plans; fi
new; WT=$w; P=docs/plans/f.md; mk; git add -A; git commit -qm p; P=Docs/Plans/f.md; if [ -e $P ]; then run; show "$n: directory typed in another case"; git ls-tree -r --name-only f docs/plans; fi
done
exit 0
