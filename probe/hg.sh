#!/usr/bin/env bash
export LC_ALL=C
bin=$1; src=$2; here=$(cd "$(dirname "$0")" && pwd); chmod +x "$here/claude"
export HOME=$(mktemp -d); mkdir -p "$HOME/.config/ralphex"
printf 'claude_command = %s\niteration_delay_ms = 0\nexternal_review_tool = none\ncodex_enabled = false\n' "$here/claude" > "$HOME/.config/ralphex/config"
git config --global user.name t; git config --global user.email t@example.com; git config --global init.defaultBranch master
new() { R=$(mktemp -d); cd "$R"; git init -q; echo x > README.md; git add .; git commit -qm init; export STUB_STATE=$(mktemp -u); }
plan='# P\n\n### Task 1: a\n- [ ] do it\n'
clean() { sed 's/\x1b\[[0-9;]*m//g' "$R.log"; }

run() { # name, then extra flags; plan path in P
  name=$1; shift; export STUB_KIND=tasks STUB_PLAN=$P
  h=$(git rev-list --all --count 2>/dev/null)
  timeout 40 "$bin" --tasks-only --no-color "$@" "$P" < /dev/null > "$R.log" 2>&1; rc=$?
  echo "ARCHIVE | $name | exit $rc | commits $h->$(git rev-list --all --count 2>/dev/null) | in completed: $([ -e "$(dirname "$P")/completed/$(basename "$P")" ] && echo yes || echo no) | tree: $(git status --porcelain 2>/dev/null | tr '\n' ',') | $(clean | grep -E 'WARN|^error|did not complete|moved plan|warning' | sed -E "s#$R#R#g; s/^\[[^]]*\] //" | tr '\n' ';' | cut -c1-900)"
}
mk() { mkdir -p "$(dirname "$P")"; printf "$plan" > "$P"; }
printf '[ui]\nusername = t <t@example.com>\n[extensions]\namend =\n' > "$HOME/.hgrc"
for ig in no yes; do
  export STUB_STATE=$(mktemp -u); R=$(mktemp -d); cd "$R"; hg init; echo x > README.md
  printf 'syntax: glob\n.ralphex/\n' > .hgignore; [ $ig = yes ] && echo 'docs/plans/**' >> .hgignore
  hg add -q README.md .hgignore; hg commit -qm init; hg phase -qp .
  mkdir -p .ralphex; echo "vcs_command = $src/scripts/hg2git/hg2git.sh" > .ralphex/config
  P=docs/plans/f.md; mk; run "hg: plan ignored=$ig"
  echo "HGLOG $(hg log --template '{desc|firstline} [{files}];')  status: $(hg status | tr '\n' ',')"
done
exit 0
