#!/usr/bin/env bash
export LC_ALL=C
bin=$1; src=$2; here=$(cd "$(dirname "$0")" && pwd); chmod +x "$here/claude"
export HOME=$(mktemp -d); mkdir -p "$HOME/.config/ralphex"
printf 'claude_command = %s\niteration_delay_ms = 0\nexternal_review_tool = none\ncodex_enabled = false\n' "$here/claude" > "$HOME/.config/ralphex/config"
git config --global user.name t; git config --global user.email t@example.com; git config --global init.defaultBranch master
new() { R=$(mktemp -d); cd "$R"; git init -q; echo x > README.md; git add .; git commit -qm init; export STUB_STATE=$(mktemp -u); }
plan='# P\n\n### Task 1: a\n- [ ] do it\n'
clean() { sed 's/\x1b\[[0-9;]*m//g' "$R.log"; }

ask() { # name kind input
  new; export STUB_KIND=$2 STUB_PLAN=none
  printf "$3" | timeout 40 "$bin" --plan "thing" --no-color > "$R.log" 2>&1; rc=$?
  echo "ASK | $1 | exit $rc | $(clean | grep -E 'ANSWER:|FEEDBACK:|DRAFT REVIEW:|error: |try again|returning to menu' | sed -E 's/^\[[^]]*\] //' | tr '\n' ';' | cut -c1-260)"
}
which fzf && echo "fzf present"
ask "valid number" question '1\n'
ask "valid custom answer" question '3\nmine\n'
ask "typo, then 2" question 'abc\n2\n'
ask "bare Enter, then 1" question '\n1\n'
ask "out of range, then 1" question '9\n1\n'
ask "empty custom answer, then 1" question '3\n\n1\n'
ask "typo, then end of input" question 'abc\n'
ask "draft: accept" draft '1\n'
ask "draft: revise with feedback" draft '2\nmore\n'
ask "draft: revise with empty feedback, then accept" draft '2\n\n1\n'
mkdir -p "$HOME/fz"; cat > "$HOME/fz/fzf" <<'F'
#!/usr/bin/env bash
cat > /dev/null
if [[ -e "$STUB_STATE.fzf" ]]; then echo A; else touch "$STUB_STATE.fzf"; echo "Other (type your own answer)"; fi
F
chmod +x "$HOME/fz/fzf"; old=$PATH; export PATH="$HOME/fz:$PATH"
ask "fzf: empty custom answer, then A" question '\n'
export PATH=$old

run() { # name, then extra flags; plan path in P
  name=$1; shift; export STUB_KIND=tasks STUB_PLAN=$P
  h=$(git rev-list --all --count 2>/dev/null)
  timeout 40 "$bin" --tasks-only --no-color "$@" "$P" < /dev/null > "$R.log" 2>&1; rc=$?
  echo "ARCHIVE | $name | exit $rc | commits $h->$(git rev-list --all --count 2>/dev/null) | in completed: $([ -e "$(dirname "$P")/completed/$(basename "$P")" ] && echo yes || echo no) | tree: $(git status --porcelain 2>/dev/null | tr '\n' ',') | $(clean | grep -E 'WARN|^error|did not complete|moved plan|warning' | sed -E "s#$R#R#g; s/^\[[^]]*\] //" | tr '\n' ';' | cut -c1-900)"
}
mk() { mkdir -p "$(dirname "$P")"; printf "$plan" > "$P"; }
new; P=docs/plans/f.md; mk; run "untracked plan"
new; P=docs/plans/f.md; mk; git add .; git commit -qm p; run "tracked plan"
new; P=docs/plans/f.md; mk; echo 'docs/plans/' > .gitignore; git add .gitignore; git commit -qm i; run "ignored plans directory"; clean | tail -14 | sed "s#$R#/repo#g; s/^/RAW /"
new; P=docs/plans/f.md; mk; echo 'completed/' > .gitignore; git add .gitignore; git commit -qm i; run "ignored completed directory, untracked plan"
new; git checkout -qb feat; P=docs/plans/f.md; mk; echo 'completed/' > .gitignore; git add .gitignore; git commit -qm i; run "ignored completed directory, untracked plan, feature branch"
new; git checkout -qb feat; P=docs/plans/f.md; mk; run "untracked plan, feature branch"
new; P=docs/plans/f.md; mk; echo 'docs/plans/' > .gitignore; git add -f .; git commit -qm i; run "tracked plan in ignored directory"
new; P=docs/plans/f.md; mk; echo 'docs/plans/' > .git/info/exclude; run "ignored through info/exclude"
new; git checkout -qb feat; P=$(mktemp -d)/f.md; mk; run "plan outside the repository, feature branch"
new; P=$(mktemp -d)/f.md; mk; run "plan outside the repository, default branch"
new; git checkout -qb feat; O=$(mktemp -d); mkdir docs; ln -s "$O" docs/plans; git add docs; git commit -qm l; P=docs/plans/f.md; mk; run "docs/plans is a link to another directory, feature branch"
new; P=docs/plans/f.md; mk; echo 'docs/plans/' > .gitignore; git add .gitignore; git commit -qm i; mkdir docs/plans/completed; echo old > docs/plans/completed/f.md; run "ignored plan, completed copy exists"
new; P=docs/plans/f.md; mk; git add .; git commit -qm p; printf '#!/bin/sh\ngrep -q "^move completed" "$1" && exit 1\nexit 0\n' > .git/hooks/commit-msg; chmod +x .git/hooks/commit-msg; run "tracked plan, hook rejects the commit"
new; P=docs/plans/f.md; mk; git add .; git commit -qm p; run "worktree, tracked plan" --worktree
new; P=docs/plans/f.md; mk; echo 'docs/plans/' > .gitignore; git add .gitignore; git commit -qm i; run "worktree, ignored plan" --worktree
if command -v hg > /dev/null; then
  printf '[ui]\nusername = t <t@example.com>\n' > "$HOME/.hgrc"
  export STUB_STATE=$(mktemp -u); R=$(mktemp -d); cd "$R"; hg init; echo x > README.md; printf 'syntax: glob\n.ralphex/\ndocs/plans/**\n' > .hgignore; hg add -q README.md .hgignore; hg commit -qm init
  mkdir -p .ralphex; echo "vcs_command = $src/scripts/hg2git/hg2git.sh" > .ralphex/config; P=docs/plans/f.md; mk; run "hg: ignored plan"; echo "  hg log: $(hg log --template '{desc|firstline};')  status: $(hg status | tr '\n' ',')"
fi
export PATH="$HOME/fz:$PATH"
rm -f "$HOME"/nothing
ask "fzf: empty custom answer, second line piped" question '\nmine\n'
printf '#!/bin/sh\nexit 130\n' > "$HOME/fz/fzf"
ask "fzf: Escape" question 'x\n'
export PATH=$old
for k in question draft; do
  new; export STUB_KIND=$k STUB_PLAN=none
  yes | timeout 5 "$bin" --plan thing --no-color > "$R.log" 2>&1; rc=${PIPESTATUS[1]}
  echo "ASK | yes piped, $k | exit $rc (124 is the 5 s timeout) | asked again: $(grep -c 'try again' "$R.log")"
done
new; export STUB_KIND=question; mkfifo "$R.in"
set -m; "$bin" --plan thing --no-color < "$R.in" > "$R.log" 2>&1 & pid=$!; set +m
exec 9> "$R.in"; sleep 2; echo abc >&9; sleep 2
alive=$(kill -0 $pid 2>/dev/null && echo yes || echo no); kill -INT $pid 2>/dev/null
for k in 1 2 3 4 5 6 7 8; do kill -0 $pid 2>/dev/null || break; sleep 1; done
kill -0 $pid 2>/dev/null && { echo "STILL RUNNING"; kill -9 $pid; }
wait $pid; rc=$?; exec 9>&-
echo "ASK | typo, then Ctrl+C | alive after the typo: $alive | exit $rc after ${k}s | $(clean | tail -4 | tr '\n' ';')"

sub() { S=$(mktemp -d); ( cd "$S"; git init -q; echo k > keep; git add .; git commit -qm s ); git -c protocol.file.allow=always submodule --quiet add "$S" docs/plans; git commit -qm sm; P=docs/plans/f.md; mk; }
inner() { ( cd docs/plans; git add .; git commit -qm p ); }
new; git checkout -qb feat; sub; run "submodule, untracked plan, feature branch"; clean | tail -6 | sed "s#$R#/repo#g; s/^/RAW /"
new; git checkout -qb feat; sub; inner; git add docs/plans; git commit -qm bump; run "submodule, committed plan, feature branch"; echo "  inside: $(git -C docs/plans status --porcelain | tr '\n' ',')"
new; sub; inner; git add docs/plans; git commit -qm bump; run "submodule, committed plan, default branch"
new; echo 'docs/plans/' > .gitignore; git add .; git commit -qm i; mkdir -p docs/plans; git -C docs/plans init -q; P=docs/plans/f.md; mk; inner; run "ignored docs/plans that is its own repository"; echo "  inside: $(git -C docs/plans status --porcelain | tr '\n' ',')"
exit 0
