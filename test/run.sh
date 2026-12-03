#!/usr/bin/env bash
# Runs statusline.sh against every test/*.json and compares the output
# (ANSI colors stripped) with test/expected/<name>.txt.
#   test/run.sh            run the tests
#   test/run.sh --update   rewrite the expected files from current output
set -u

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
update=0; [ "${1:-}" = "--update" ] && update=1

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT          # removes only the mktemp dir created above
mkdir -p "$work/home/proj" "$work/cache"

export HOME="$work/home" TMPDIR="$work/cache" CLAUDE_STATUSLINE_NOW=1796276000
strip() { sed $'s/\033\\[[0-9;]*m//g'; }

run() { ( cd "$1" && "$root/statusline.sh" ) | strip; }
raw() { ( cd "$1" && "$root/statusline.sh" ) | sed $'s/\033/\\e/g'; }  # escapes made visible

pass=0; fail=0
check() { # name actual
  local name=$1 actual=$2 exp="$root/test/expected/$1.txt"
  if [ "$update" = 1 ]; then
    mkdir -p "$root/test/expected"; printf '%s\n' "$actual" >"$exp"; echo "updated $name"; return
  fi
  if [ -f "$exp" ] && [ "$actual" = "$(cat "$exp")" ]; then
    pass=$((pass + 1)); echo "ok   $name"
  else
    fail=$((fail + 1)); echo "FAIL $name"
    diff <(printf '%s\n' "$actual") "$exp" 2>&1 | sed 's/^/     /'
  fi
}

for f in "$root"/test/*.json; do
  name=$(basename "$f" .json)
  check "$name" "$(run "$work/home/proj" <"$f")"
done

# colors: keep the escape codes (green < 50, yellow < 80, red >= 80)
for name in full mid high; do
  check "colors-$name" "$(raw "$work/home/proj" <"$root/test/$name.json")"
done

# git: clean branch, dirty tree, ahead of upstream
repo="$work/repo"; mkdir "$repo"
g() { git -C "$repo" -c user.name=t -c user.email=t@t "$@"; }
g init -q -b main && echo a >"$repo/a" && g add a && g commit -qm init
input='{"model":{"display_name":"M"},"workspace":{"current_dir":"'$repo'"}}'
gitline() { rm -f "$TMPDIR"/claude-statusline-*/* 2>/dev/null   # test cache only
  printf '%s' "$input" | "$root/statusline.sh" | strip | sed -n 2p | sed "s#$repo#<repo>#"; }
check git-clean "$(gitline)"
echo b >>"$repo/a"
check git-dirty "$(gitline)"
g commit -qam two
g clone -q "$repo" "$work/clone" && git -C "$work/clone" -c user.name=t -c user.email=t@t commit -q --allow-empty -m x
repo="$work/clone"; input='{"workspace":{"current_dir":"'$repo'"}}'
check git-ahead "$(gitline)"

[ "$update" = 1 ] && exit 0
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
