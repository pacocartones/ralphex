#!/usr/bin/env bash
# usage: hf1-cases.sh RALPHEX_BINARY HG2GIT_SCRIPT ; real Mercurial, stubs for the reviewer and claude
# prints case<TAB>result: rounds of the external review out of 5, with review_patience = 2
set -u
RX="$1"; S="$2"
root=$(mktemp -d)
export HGUSER=t HGRCPATH=/dev/null

# case_ NAME SETUP EVAL_BODY [HGRC] [PATIENCE]
case_() {
  local name="$1" setup="$2" body="$3" rc="${4:-}" patience="${5:-2}"
  local d="$root/$name"; mkdir -p "$d/bin" "$d/cfg" "$d/repo"
  printf '#!/usr/bin/env bash\necho round >> "%s/rounds"\necho "finding: rename x"\n' "$d" > "$d/bin/custom"
  printf '#!/usr/bin/env bash\ncat >/dev/null\nn=$(wc -l < "%s/rounds" | tr -d " ")\n%s\nprintf "%%s\\n" "{\\"type\\":\\"content_block_delta\\",\\"delta\\":{\\"type\\":\\"text_delta\\",\\"text\\":\\"disagree\\"}}" "{\\"type\\":\\"result\\",\\"result\\":\\"\\"}"\n' "$d" "$body" > "$d/bin/claude"
  chmod +x "$d"/bin/*
  printf 'iteration_delay_ms = 1\nvcs_command = %s\ndefault_branch = default\nexternal_review_tool = custom\ncustom_review_script = %s/bin/custom\nmax_external_iterations = 5\nreview_patience = %s\nmove_plan_on_completion = false\n' "$S" "$d" "$patience" > "$d/cfg/config"
  printf '%s\n' "$rc" > "$d/hgrc"
  ( export HGRCPATH="$d/hgrc"; cd "$d/repo" && hg init -q && printf 'syntax: glob\n.ralphex/\n*.log\n' > .hgignore && echo one > a.txt && printf '\0\1' > b.bin && mkdir sub && echo s > sub/s.txt && hg add -q && hg commit -qm init
    eval "$setup"
    PATH="$d/bin:$PATH" HOME="$d" timeout 100 "$RX" --config-dir "$d/cfg" --no-color --external-only </dev/null > "$d/out" 2>&1; echo "exit=$?" >> "$d/out" )
  { echo "rounds=$(wc -l < "$d/rounds" | tr -d ' ')"; grep -oE 'stalemate detected after [0-9]+|max custom iterations|warning: failed to get diff fingerprint.*|^error:.*|^exit=.*' "$d/out" | sed "s#$root##g; s#$S#hg2git.sh#g" | sort | uniq -c | sed -E 's/^ +//'; } | tr '\n' ' ' > "$d/row"
}
i=0; names=()
go_() { names+=("$1"); case_ "$@" & i=$((i+1)); [ $((i % 6)) -eq 0 ] && wait; return 0; }
go_ no-change ':' ':'
go_ no-change-dirty-tree 'echo two >> a.txt; echo new > "new file.txt"' ':'
go_ no-change-odd-names 'echo x > "-dash"; echo x > "two  spaces"; echo x > "$(printf "new\nline")"; echo x > "ñandú.txt"; ln -s nowhere dangling' ':'
go_ no-change-20-untracked 'for f in $(seq 20); do echo $f > u$f; done' ':'
go_ no-change-public 'hg phase -q --public -r .' ':'
go_ no-change-missing-file 'rm a.txt' ':'
go_ edit-tracked ':' 'echo $n >> a.txt'
go_ edit-tracked-in-sub ':' 'echo $n >> sub/s.txt'
go_ edit-binary ':' 'printf "\\0\\1$n" > b.bin'
go_ edit-untracked 'echo x > u.txt' 'echo $n > u.txt'
go_ edit-untracked-same-size 'echo 0 > u.txt' 'echo $n > u.txt'
go_ new-untracked-each-round ':' 'echo x > "u $n.txt"'
go_ new-added-each-round ':' 'echo x > "u$n.txt"; hg add -q "u$n.txt"'
go_ chmod-each-round ':' 'if [ $((n % 2)) = 1 ]; then chmod +x a.txt; else chmod -x a.txt; fi'
go_ amend-each-round ':' 'echo $n >> a.txt; hg amend -q -m init 2>/dev/null || hg commit -q --amend -m init'
go_ commit-each-round ':' 'echo $n >> a.txt; hg commit -qm "fix $n"'
go_ revert-back-and-forth ':' 'if [ $((n % 2)) = 1 ]; then echo y >> a.txt; else hg revert -q --no-backup a.txt; fi'
go_ edit-only-round-2 ':' '[ "$n" = 2 ] && echo y >> a.txt'
go_ ignored-file-each-round ':' 'echo $n > x.log'
go_ hgrc-binary ':' 'printf "\\0\\1$n" > b.bin' $'[diff]\nnobinary = True\nnoprefix = True\n[ui]\ncolor = always\nverbose = True'
go_ hgrc-untracked 'mkdir -p d && echo 0 > d/u.txt' 'echo $n > d/u.txt' $'[commands]\nstatus.terse = u\nstatus.relative = True\nstatus.verbose = True\n[defaults]\nstatus = --modified\ndiff = --stat'
go_ hgrc-no-change 'echo 0 > u.txt; echo y >> a.txt' ':' $'[commands]\nstatus.verbose = True\n[ui]\nverbose = True\ndebug = True'
go_ whitespace-hgrc ':' 'printf "%$((n))sone\n" "" > a.txt' $'[diff]\nignorews = True'
go_ rm-each-round 'for f in $(seq 5); do echo $f > t$f; done; hg add -q t?; hg commit -qm t' 'rm "t$n"'
go_ hg-rm-each-round 'for f in $(seq 5); do echo $f > t$f; done; hg add -q t?; hg commit -qm t' 'hg rm -q "t$n"'
go_ hg-mv-each-round 'echo x > m0; hg add -q m0; hg commit -qm t' 'hg mv -q "m$((n - 1))" "m$n"'
go_ trailing-space-each-round 'echo two >> a.txt' 'printf "one\ntwo%${n}s\n" "" > a.txt'
go_ hgrc-ignorewsamount 'printf "a b\n" > a.txt; hg commit -qm t' 'printf "a %${n}sb\n" "" > a.txt' $'[diff]\nignorewsamount = True'
go_ hgrc-ignorewseol ':' 'printf "one%${n}s\n" "" > a.txt' $'[diff]\nignorewseol = True'
go_ hgrc-ignoreblanklines ':' 'echo >> a.txt' $'[diff]\nignoreblanklines = True'
go_ ralphex-not-ignored 'printf "syntax: glob\n*.log\n" > .hgignore; hg commit -qm ign' ':'
go_ patience-off ':' ':' '' 0
go_ patience-1 ':' ':' '' 1
wait
for n in "${names[@]}"; do printf '%s\t%s\n' "$n" "$(cat "$root/$n/row")"; done
