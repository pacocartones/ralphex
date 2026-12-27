#!/usr/bin/env bash
# the same question under git: an edit in a submodule in each round, and controls
set -u
RX="$1"; root=$(mktemp -d)
git config --global user.name t; git config --global user.email t@example.com
git config --global protocol.file.allow always; git config --global init.defaultBranch master
git init -q "$root/src"; (cd "$root/src"; echo 1 > f; git add f; git commit -qm s)
cp ~/.gitconfig "$root/gitconfig"
run() { local d="$root/$1"; mkdir -p "$d/bin" "$d/cfg" "$d/repo"; cp "$root/gitconfig" "$d/.gitconfig"
  printf '#!/usr/bin/env bash\necho round >> "%s/rounds"\necho "finding: rename x"\n' "$d" > "$d/bin/custom"
  printf '#!/usr/bin/env bash\ncat >/dev/null\nn=$(wc -l < "%s/rounds" | tr -d " ")\n%s\nprintf "%%s\\n" "{\\"type\\":\\"content_block_delta\\",\\"delta\\":{\\"type\\":\\"text_delta\\",\\"text\\":\\"disagree\\"}}" "{\\"type\\":\\"result\\",\\"result\\":\\"\\"}"\n' "$d" "$2" > "$d/bin/claude"
  chmod +x "$d"/bin/*
  printf 'iteration_delay_ms = 1\ndefault_branch = master\nexternal_review_tool = custom\ncustom_review_script = %s/bin/custom\nmax_external_iterations = 5\nreview_patience = 2\n' "$d" > "$d/cfg/config"
  ( cd "$d/repo"; git init -q; echo .ralphex/ > .gitignore; echo one > a.txt; git submodule --quiet add "$root/src" sub2; git add -A; git commit -qm init
    PATH="$d/bin:$PATH" HOME="$d" timeout 100 "$RX" --config-dir "$d/cfg" --no-color --external-only < /dev/null > "$d/out" 2>&1 )
  echo "GIT $1 rounds=$(wc -l < "$d/rounds") $(grep -oE 'stalemate detected after [0-9]+|max custom iterations|warning:.*|^error:.*' "$d/out" | sort | uniq -c | tr '\n' ' ')"; }
run no-change ':'
run edit-tracked 'echo $n >> a.txt'
run submodule-edit-each-round 'echo $n >> sub2/f'
run submodule-new-untracked-each-round 'echo $n > sub2/u$n'
run submodule-commit-each-round 'echo $n >> sub2/f; git -C sub2 commit -qam "s$n"'
