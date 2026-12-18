#!/usr/bin/env bash
# Claude Code status line (three lines). Reads the session JSON on stdin. Local only: no network, no usage.
#   line 1: model · folder · git branch (* = uncommitted changes) · context used
#   line 2: plan limits left out of 100 (5-hour and weekly), like a battery, when each window resets,
#           and a warning when your current pace would run a limit out before it resets
#   line 3: session length · lines added/removed · effort level · prompt cache time left
# Needs jq. Parts Claude Code doesn't send are left out (e.g. no limits when signed in with an API key).

input=$(cat)

# Read every field in one jq call. \x1f separates fields so empty ones survive `read`.
IFS=$'\x1f' read -r model dir ctx u5 r5 u7 r7 dur_ms added removed effort cwarm cexp < <(
  printf '%s' "$input" | jq -r '[
    (.model.display_name // .model.id // "?"),
    (.workspace.current_dir // .workspace.project_dir // .cwd // ""),
    (.context_window.used_percentage // ""),
    (.rate_limits.five_hour.used_percentage // ""), (.rate_limits.five_hour.resets_at // ""),
    (.rate_limits.seven_day.used_percentage // ""), (.rate_limits.seven_day.resets_at // ""),
    (.cost.total_duration_ms // ""), (.cost.total_lines_added // ""), (.cost.total_lines_removed // ""),
    (.effort.level // ""),
    (if .prompt_cache.warm == null then "" else .prompt_cache.warm end), (.prompt_cache.expires_at // "")
  ] | map(tostring) | join("\u001f")' 2>/dev/null | tr -d '\r')   # Windows jq ends lines with \r\n
[ -z "$dir" ] && dir=$PWD
now=$(date +%s)

# colours (ANSI)
dim=$'\e[2m'; rst=$'\e[0m'; cyan=$'\e[36m'; green=$'\e[32m'; yellow=$'\e[33m'; mag=$'\e[35m'; red=$'\e[31m'
sep=" ${dim}│${rst} "

dur() {   # seconds -> "3d 4h" / "2h 13m" / "45m"
  local s=$1; [ "$s" -lt 0 ] && s=0
  local d=$(( s / 86400 )) h=$(( s % 86400 / 3600 )) m=$(( s % 3600 / 60 ))
  if [ "$d" -gt 0 ]; then printf '%dd %dh' "$d" "$h"; elif [ "$h" -gt 0 ]; then printf '%dh %dm' "$h" "$m"; else printf '%dm' "$m"; fi
}

# ---- line 1 -------------------------------------------------------------------------------
folder=$(basename "$dir")
line1="${cyan}${model}${rst}${sep}${folder}"
# --no-optional-locks: never take git's index lock, so this can't clash with git commands Claude runs
branch=$(git --no-optional-locks -C "$dir" symbolic-ref --short -q HEAD 2>/dev/null || git --no-optional-locks -C "$dir" rev-parse --short HEAD 2>/dev/null)
if [ -n "$branch" ]; then
  dirty=""; [ -n "$(git --no-optional-locks -C "$dir" status --porcelain 2>/dev/null | head -1)" ] && dirty="*"
  line1+="${sep}${mag}⎇ ${branch}${dirty}${rst}"
fi
if [ -n "$ctx" ]; then
  pct=${ctx%.*}; col=$green
  [ "$pct" -ge 60 ] && col=$yellow
  [ "$pct" -ge 85 ] && col=$red
  line1+="${sep}${col}ctx ${pct}%${rst}"
fi

# ---- line 2: plan limits ------------------------------------------------------------------
bar() {   # 10-cell battery bar for $1 (0-100) left
  local n=$(( ($1 + 5) / 10 )) i out=""
  for i in 1 2 3 4 5 6 7 8 9 10; do [ "$i" -le "$n" ] && out+="█" || out+="░"; done
  printf '%s' "$out"
}
limit() {   # $1 label, $2 used %, $3 resets_at (epoch s), $4 window length (s), $5 clock format
  local used=${2%.*} at=$3 win=$4 left col elapsed out_at
  [ -z "$used" ] && return
  left=$(( 100 - used )); [ "$left" -lt 0 ] && left=0
  col=$green; [ "$left" -le 40 ] && col=$yellow; [ "$left" -le 15 ] && col=$red
  printf '%s %s%s %d/100 left%s' "$1" "$col" "$(bar "$left")" "$left" "$rst"
  [ -z "$at" ] && return
  at=${at%.*}
  printf ' %s· resets in %s (%s)%s' "$dim" "$(dur $(( at - now )))" "$(date -d "@$at" +"$5")" "$rst"
  # Pace: at the rate used so far this window, when would it hit 100%? Warn only if that's before
  # the reset, and only once 5% of the window has passed (earlier guesses are noise).
  elapsed=$(( win - (at - now) ))
  if [ "$used" -gt 0 ] && [ "$used" -lt 100 ] && [ "$elapsed" -ge $(( win / 20 )) ]; then
    out_at=$(( now + (100 - used) * elapsed / used ))
    [ "$out_at" -lt "$at" ] && printf ' %s⚠ runs out ~%s%s' "$red" "$(date -d "@$out_at" +"$5")" "$rst"
  fi
}
five=$(limit "5h" "$u5" "$r5" 18000 "%H:%M")
week=$(limit "week" "$u7" "$r7" 604800 "%a %H:%M")
line2="$five"
[ -n "$week" ] && line2+="${line2:+$sep}$week"

# ---- line 3: session ----------------------------------------------------------------------
parts=()
[ -n "$dur_ms" ] && parts+=("⏱ $(dur $(( ${dur_ms%.*} / 1000 )))")
[ -n "$added$removed" ] && parts+=("${green}+${added:-0}${rst} ${red}−${removed:-0}${rst}")
[ -n "$effort" ] && parts+=("effort ${effort}")
if [ "$cwarm" = "true" ] && [ -n "$cexp" ] && [ "${cexp%.*}" -gt "$now" ]; then
  cleft=$(( ${cexp%.*} - now )); col=$green; [ "$cleft" -lt 300 ] && col=$yellow
  parts+=("${col}cache $(dur "$cleft")${rst}")
elif [ -n "$cwarm" ]; then
  parts+=("${dim}cache cold${rst}")
fi
line3=""
for p in "${parts[@]}"; do line3+="${line3:+$sep}$p"; done

printf '%s\n' "$line1"
[ -n "$line2" ] && printf '%s\n' "$line2"
[ -n "$line3" ] && printf '%s\n' "$line3"
exit 0
