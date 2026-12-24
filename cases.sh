#!/usr/bin/env bash
# rx-IG1: the built binary with a stub agent, one line per plan to archive
export LC_ALL=C
bin=$(mktemp -d)/ralphex; go build -o "$bin" ./cmd/ralphex || exit 1
stub=$(mktemp -d)/claude
cat > "$stub" <<'P'
#!/usr/bin/env python3
import glob, json, os, sys
sys.stdin.read()
for p in [os.environ["STUB_PLAN"]] + glob.glob("docs/plans/*.md"):
    if os.path.exists(p):
        s = open(p).read()
        open(p, "w").write(s.replace("[ ]", "[x]"))
print(json.dumps({"type": "content_block_delta", "delta": {"type": "text_delta", "text": "<<<RALPHEX:ALL_TASKS_DONE>>>\n"}}))
print(json.dumps({"type": "result", "result": ""}))
P
chmod +x "$stub"
export HOME=$(mktemp -d); mkdir -p "$HOME/.config/ralphex"
printf 'claude_command = %s\niteration_delay_ms = 0\nexternal_review_tool = none\ncodex_enabled = false\n' "$stub" > "$HOME/.config/ralphex/config"
git config --global user.name t; git config --global user.email t@example.com; git config --global init.defaultBranch master
new() { R=$(mktemp -d); cd "$R"; git init -q; echo x > README.md; git add .; git commit -qm init; }
mk() { mkdir -p "$(dirname "$P")"; printf '# P\n\n### Task 1: a\n- [ ] do it\n' > "$P"; }
ignore() { echo "$1" > .gitignore; git add .gitignore; git commit -qm i; }
run() {
  export STUB_PLAN=$P; h=$(git rev-list --all --count)
  timeout 40 "$bin" --tasks-only --no-color "$P" < /dev/null > "$R.log" 2>&1; rc=$?
  moved=no; [ -e "$(dirname "$P")/completed/$(basename "$P")" ] && moved=yes
  bad=no; grep -q 'plan archive did not complete' "$R.log" && bad=yes
  printf '%s\texit %s, %s new commits, in completed: %s, archive reported as failed: %s\n' "$1" "$rc" "$(($(git rev-list --all --count) - h))" "$moved" "$bad"
}
P=docs/plans/f.md
new; mk; run "untracked plan"
new; mk; git add .; git commit -qm p; run "tracked plan"
new; git checkout -qb feat; mk; run "untracked plan, feature branch"
new; mk; echo 'docs/plans/' > .gitignore; git add -f .; git commit -qm i; run "tracked plan in ignored directory"
new; mk; ignore 'completed/'; run "ignored completed directory, untracked plan"
new; mk; ignore 'docs/plans/'; run "ignored plans directory"
new; mk; echo 'docs/plans/' > .git/info/exclude; run "ignored through info/exclude"
new; git checkout -qb feat; mk; ignore 'completed/'; run "ignored completed directory, untracked plan, feature branch"
new; git checkout -qb feat; P=$(mktemp -d)/f.md; mk; run "plan outside the repository, feature branch"
P=docs/plans/f.md
new; mk; git add .; git commit -qm p; printf '#!/bin/sh\ngrep -q "^move completed" "$1" && exit 1\nexit 0\n' > .git/hooks/commit-msg; chmod +x .git/hooks/commit-msg; run "tracked plan, hook rejects the commit"
