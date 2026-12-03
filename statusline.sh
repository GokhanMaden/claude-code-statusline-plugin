#!/usr/bin/env bash
# Claude Code statusline: model, effort, thinking, rate limits, context bar,
# git branch (+dirty) and working directory.
# Reads the statusline JSON on stdin. Needs: bash, jq. git is optional.
# CLAUDE_STATUSLINE_NOW overrides the clock (used by tests).
# Spawns one jq per run; git only runs when the per-directory cache is stale.

CACHE_TTL=${CLAUDE_STATUSLINE_GIT_TTL:-5}   # seconds
BAR_WIDTH=${CLAUDE_STATUSLINE_BAR_WIDTH:-10}
ICON=${CLAUDE_STATUSLINE_ICON:-🧠}

if ! command -v jq >/dev/null 2>&1; then
  printf 'statusline: jq not found (install with: brew install jq)\n'
  exit 0
fi

input=$(cat)

# One jq call extracts everything, separated by \x1f so empty fields survive.
# Note: 'add' (not '+') so a missing key yields "", and 'tostring' on numbers.
fields=$(printf '%s' "$input" | jq -r '
  def s: if . == null then "" else tostring end;
  def pct: if . == null then "" else (. * 10 | round / 10) end;
  (env.CLAUDE_STATUSLINE_NOW // "" | if . == "" then (now | floor) else tonumber end) as $now
  | (.context_window // {}) as $cw
  | ( $cw.used_percentage
      // ( if ($cw.current_usage | type) == "object" and ($cw.context_window_size // 0) > 0
           then (($cw.current_usage.input_tokens // 0)
               + ($cw.current_usage.cache_creation_input_tokens // 0)
               + ($cw.current_usage.cache_read_input_tokens // 0))
                * 100 / $cw.context_window_size
           else null end) ) as $ctx
  | [ (.model.display_name // .model.id // "" | s),
      (.effort.level // "" | s),
      (if .thinking.enabled == true then "1" else "" end),
      ($ctx | if . == null then "" else round end | s),
      (.rate_limits.five_hour.used_percentage | pct | s),
      (.rate_limits.five_hour.resets_at | if . == null then "" else (. - $now) end | s),
      (.rate_limits.seven_day.used_percentage | pct | s),
      (.rate_limits.seven_day.resets_at | if . == null then "" else (. - $now) end | s),
      (.workspace.current_dir // .cwd // "" | s),
      ($now | s)
    ] | join("\u001f")
' 2>/dev/null)

IFS=$'\x1f' read -r model effort think ctx p5 r5 p7 r7 dir now <<<"$fields"
[ -z "$dir" ] && dir=$PWD
[ -z "$model" ] && model="Claude"

# ---------- colors ----------
E=$'\033'
RST="${E}[0m"; DIM="${E}[2m"; BOLD="${E}[1m"
GRN="${E}[32m"; YEL="${E}[33m"; RED="${E}[31m"; MAG="${E}[35m"; CYN="${E}[36m"; BLU="${E}[34m"
SEP=" ${DIM}·${RST} "

# color for a percentage: <50 green, <80 yellow, else red
level_color() {
  local n=${1%%.*}
  [ -z "$n" ] && n=0
  if [ "$n" -ge 80 ]; then printf '%s' "$RED"
  elif [ "$n" -ge 50 ]; then printf '%s' "$YEL"
  else printf '%s' "$GRN"; fi
}

# seconds -> "3d4h" / "2h13m" / "42m"
human_dur() {
  local s=${1%%.*}
  [ -z "$s" ] && return
  [ "$s" -lt 0 ] && s=0
  local d=$((s / 86400)) h=$((s % 86400 / 3600)) m=$((s % 3600 / 60))
  if [ "$d" -gt 0 ]; then printf '%dd%dh' "$d" "$h"
  elif [ "$h" -gt 0 ]; then printf '%dh%02dm' "$h" "$m"
  else printf '%dm' "$m"; fi
}

limit_segment() { # label pct remaining_seconds
  local label=$1 p=$2 r=$3 out
  out="${DIM}${label}${RST} $(level_color "$p")${p}%${RST}"
  [ -n "$r" ] && out="$out ${DIM}↻$(human_dur "$r")${RST}"
  printf '%s' "$out"
}

# ---------- line 1: icon, model, effort, thinking, limits ----------
line1="${ICON} ${BOLD}${model}${RST}"
[ -n "$effort" ] && line1="$line1$SEP$effort"
[ -n "$think" ] && line1="$line1$SEP${MAG}think${RST}"
[ -n "$p5" ] && line1="$line1$SEP$(limit_segment 5h "$p5" "$r5")"
[ -n "$p7" ] && line1="$line1$SEP$(limit_segment 7d "$p7" "$r7")"

# ---------- git (cached per directory) ----------
git_info=""
if command -v git >/dev/null 2>&1; then
  cache_dir="${TMPDIR:-/tmp}/claude-statusline-$(id -u 2>/dev/null || echo u)"
  key=${dir//\//_}
  cache_file="$cache_dir/$key"
  cached_at=""; cached_val=""
  if [ -f "$cache_file" ]; then
    { IFS= read -r cached_at; IFS= read -r cached_val; } <"$cache_file"
  fi
  if [ -n "$now" ] && [ -n "$cached_at" ] && [ $((now - cached_at)) -lt "$CACHE_TTL" ] 2>/dev/null; then
    git_info=$cached_val
  else
    # porcelain v2 --branch gives branch name, ahead/behind and changes in one call
    status=$(git -C "$dir" --no-optional-locks status --porcelain=v2 --branch \
      --untracked-files=no 2>/dev/null)
    if [ -n "$status" ]; then
      head=""; oid=""; ab=""; dirty=""
      while IFS= read -r l; do
        case $l in
          "# branch.head "*) head=${l#\# branch.head } ;;
          "# branch.oid "*)  oid=${l#\# branch.oid } ;;
          "# branch.ab "*)   ab=${l#\# branch.ab } ;;
          "#"*) ;;
          *) dirty="*" ;;
        esac
      done <<<"$status"
      [ "$head" = "(detached)" ] && head="@${oid:0:7}"
      git_info="$head$dirty"
      if [ -n "$ab" ]; then
        a=${ab%% *}; a=${a#+}; b=${ab##* }; b=${b#-}
        [ "$a" != "0" ] && git_info="$git_info ↑$a"
        [ "$b" != "0" ] && git_info="$git_info ↓$b"
      fi
    fi
    if [ -n "$now" ]; then
      mkdir -p "$cache_dir" 2>/dev/null &&
        printf '%s\n%s\n' "$now" "$git_info" >"$cache_file.$$" 2>/dev/null &&
        mv -f "$cache_file.$$" "$cache_file" 2>/dev/null
    fi
  fi
fi

# ---------- line 2: context bar, dir, branch ----------
short_dir=$dir
case $short_dir in "$HOME"*) short_dir="~${short_dir#"$HOME"}" ;; esac

line2=""
if [ -n "$ctx" ]; then
  n=${ctx%%.*}
  [ "$n" -gt 100 ] && n=100
  [ "$n" -lt 0 ] && n=0
  filled=$(( (n * BAR_WIDTH + 50) / 100 ))
  [ "$n" -gt 0 ] && [ "$filled" -eq 0 ] && filled=1
  bar=""; i=0
  while [ $i -lt "$BAR_WIDTH" ]; do
    if [ $i -lt "$filled" ]; then bar="${bar}█"; else bar="${bar}░"; fi
    i=$((i + 1))
  done
  c=$(level_color "$n")
  line2="${c}${bar}${RST} ${c}${ctx}%${RST}$SEP"
fi
line2="$line2${BLU}${short_dir}${RST}"
if [ -n "$git_info" ]; then
  case $git_info in
    *"*"*) gc=$YEL ;;
    *) gc=$CYN ;;
  esac
  line2="$line2$SEP${gc}⎇ ${git_info}${RST}"
fi

printf '%s\n%s\n' "$line1" "$line2"
