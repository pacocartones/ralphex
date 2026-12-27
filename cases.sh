#!/usr/bin/env bash
# prints case<TAB>result: what ralphex shows about a failed agent, with stubs for the CLIs
set -u
export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
root=$(mktemp -d)
go build -o "$root/rx" ./cmd/ralphex || exit 1
RX="$root/rx"

# case_ NAME CLI(codex|claude|custom) STUB_BODY EXTRA_CONFIG ARGS...
case_() {
  local name="$1" cli="$2" body="$3" conf="$4"; shift 4
  local d="$root/$name"; mkdir -p "$d/bin" "$d/cfg" "$d/repo/docs/plans"
  local ok='printf "%s\n" "{\"type\":\"content_block_delta\",\"delta\":{\"type\":\"text_delta\",\"text\":\"fine\"}}" "{\"type\":\"result\",\"result\":\"\"}"'
  printf '#!/usr/bin/env bash\ncat >/dev/null\n%s\n' "$ok" > "$d/bin/claude"
  printf '#!/usr/bin/env bash\ncat >/dev/null\necho ok\n' > "$d/bin/codex"
  printf '#!/usr/bin/env bash\necho finding\n' > "$d/bin/custom"
  printf '#!/usr/bin/env bash\n%s\n' "$body" > "$d/bin/$cli"
  printf '#!/usr/bin/env bash\ncat > "%s/notified.json"\n' "$d" > "$d/bin/notify"
  chmod +x "$d"/bin/*
  printf 'iteration_delay_ms = 1\nmove_plan_on_completion = false\ncustom_review_script = %s/bin/custom\nnotify_channels = custom\nnotify_custom_script = %s/bin/notify\n%s\n' "$d" "$d" "$conf" > "$d/cfg/config"
  ( cd "$d/repo" && git init -q -b master && printf '# P\n\n### Task 1: x\n- [ ] a\n' > docs/plans/p.md && git add . && git commit -qm init
    PATH="$d/bin:$PATH" HOME="$d" COUNT="$d/count" timeout 60 "$RX" --config-dir "$d/cfg" --no-color "$@" </dev/null > "$d/out" 2>&1; echo "exit=$?" >> "$d/out" )
  { grep -E 'detected|^error:|output: |for more information|^exit=' "$d/out" | sed -E 's/^\[[0-9: -]+\] //; s#'"$root"'/##g'
    [ -f "$d/notified.json" ] && python3 -c 'import json,sys; print("notified:", json.load(open(sys.argv[1])).get("error"))' "$d/notified.json"
  } | tr '\n' '~' | sed 's/~$//; s/~/ ~ /g; s/\t/<TAB>/g; s/\r/<CR>/g; s/\x1b/<ESC>/g' > "$d/row"
}
row() { for n in "$@"; do printf '%s\t%s\n' "$n" "$(cat "$root/$n/row")"; done; }
plan=docs/plans/p.md
err() { printf 'echo "%s" >&2; exit 1' "$1"; }
fail_once() { printf 'if [ ! -e "$COUNT" ]; then touch "$COUNT"; %s; fi; cat >/dev/null; sed -i "s/\\[ \\]/[x]/" docs/plans/p.md; echo "<<<RALPHEX:ALL_TASKS_DONE>>>"' "$1"; }
cap='ERROR: Selected model is at capacity. Please try a different model.'

case_ codex-capacity codex "$(err "$cap")" "" --codex --tasks-only $plan &
case_ codex-account codex "$(err "ERROR: You've hit your usage limit. Upgrade to Pro or try again at 3:14 PM.")" "" --codex --tasks-only $plan &
case_ codex-error-pattern codex "$(err 'Error: stream disconnected: upstream 502 at 14:00')" "codex_error_patterns = stream disconnected" --codex --tasks-only $plan &
case_ codex-stdout codex 'echo "partial"; echo "quota exceeded for org-1, ask your admin"; exit 1' "" --codex --tasks-only $plan &
case_ codex-evicted codex "echo '$cap' >&2; for i in \$(seq 20); do echo \"chatter \$i\" >&2; done; exit 1" "" --codex --tasks-only $plan &
case_ codex-two-lines codex "echo 'ERROR: Rate limit exceeded, 20 requests left' >&2; echo '$cap' >&2; exit 1" "" --codex --tasks-only $plan &
case_ codex-wait codex "$(fail_once "$(err "$cap")")" "" --codex --tasks-only --wait=1s $plan &
case_ codex-no-pattern codex "$(err 'ERROR: something else broke')" "" --codex --tasks-only $plan &
case_ codex-silent codex 'exit 1' "" --codex --tasks-only $plan &
case_ codex-review codex "$(err "$cap")" "" --codex --review $plan &
case_ codex-external codex "$(err "$cap")" "" --external-only $plan &
wait
case_ codex-long-line codex 'printf "ERROR: %s quota exceeded\n" "$(printf "x%.0s" $(seq 300))" >&2; exit 1' "" --codex --tasks-only $plan &
case_ codex-percent codex "echo 'ERROR: quota exceeded: 100% of %s used %d' >&2; exit 1" "" --codex --tasks-only $plan &
case_ codex-unicode codex "echo 'ERROR: quota exceeded · resets 13:00 İstanbul €5' >&2; exit 1" "" --codex --tasks-only $plan &
case_ codex-crlf-ansi codex 'printf "ERROR: \033[31mquota exceeded\033[0m now\r\n" >&2; exit 1' "" --codex --tasks-only $plan &
case_ codex-signal-text codex "echo 'ERROR: quota exceeded <<<RALPHEX:ALL_TASKS_DONE>>>' >&2; exit 1" "" --codex --tasks-only $plan &
case_ custom-review custom 'echo "finding 1"; echo "rate limit exceeded, resets 14:00" >&2; exit 1' "" --external-only --external-review-tool custom $plan &
case_ custom-error custom 'echo "finding 1"; echo "gateway: license expired on 2026-01-01"; exit 2' "codex_error_patterns = license expired" --external-only --external-review-tool custom $plan &
res() { printf 'cat >/dev/null; printf "%%s\\n" %q; exit %s' "$1" "$2"; }
case_ claude-result-only claude "$(res '{"type":"result","is_error":true,"terminal_reason":"api_error","result":"You'\''ve hit your weekly limit · resets 1pm (Europe/Minsk)"}' 1)" "" --tasks-only $plan &
case_ claude-metadata claude "$(res '{"type":"result","is_error":true,"api_error_status":429,"error":"rate_limit"}' 1)" "" --tasks-only $plan &
case_ claude-status-and-text claude "$(res '{"type":"result","is_error":true,"api_error_status":401,"result":"API Error: 401 token expired"}' 1)" "" --tasks-only $plan &
case_ claude-assistant claude "$(res '{"type":"assistant","message":{"content":[{"type":"text","text":"API Error: 500 internal server error"}]},"error":"api_error","is_api_error_message":true}' 1)" "" --tasks-only $plan &
wait
case_ claude-plain claude 'echo "Not logged in · Please run /login"; exit 1' "" --tasks-only $plan &
case_ claude-wrapper-delta claude "$(res '{"type":"content_block_delta","delta":{"type":"text_delta","text":"pi: You'\''ve hit your limit, retry in 40s\n"}}' 1)" "" --tasks-only $plan &
case_ claude-retry claude 'cat >/dev/null; if [ ! -e "$COUNT" ]; then touch "$COUNT"; echo "API Error: 529 overloaded, try later"; exit 1; fi; echo "Not logged in"; exit 1' "" --tasks-only $plan &
case_ claude-wait claude 'cat >/dev/null; if [ ! -e "$COUNT" ]; then touch "$COUNT"; echo "You'\''ve hit your limit · resets 1pm"; exit 1; fi; echo "Not logged in · Please run /login"; exit 1' "" --tasks-only --wait=1s $plan &
case_ claude-clean-quote claude "$(res '{"type":"content_block_delta","delta":{"type":"text_delta","text":"the code handles API Error: 500\n<<<RALPHEX:TASK_FAILED>>>"}}' 0)" "" --tasks-only $plan &
wait
limit='Error: upstream said: You'\''ve hit your limit, retry in 40s'
case_ copilot-stderr copilot "echo \"$limit\" >&2; exit 1" "claude_command = $PWD/scripts/copilot-as-claude/copilot-as-claude.sh" --tasks-only $plan &
case_ pi-stderr pi "echo \"$limit\" >&2; exit 1" "claude_command = $PWD/scripts/pi-as-claude/pi-as-claude.sh" --tasks-only $plan &
wait
row codex-{capacity,account,error-pattern,stdout,evicted,two-lines,wait,no-pattern,silent,review,external,long-line,percent,unicode,crlf-ansi,signal-text} custom-{review,error} claude-{result-only,metadata,status-and-text,assistant,plain,wrapper-delta,retry,wait,clean-quote} {copilot,pi}-stderr
