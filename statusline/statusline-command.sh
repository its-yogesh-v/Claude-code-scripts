#!/usr/bin/env bash
# Claude Code status line (two lines). Reads the session JSON on stdin.
#   line 1: model · folder · git branch · context used
#   line 2: plan limits left out of 100 (5-hour and weekly), like a battery, and when each window resets
# Needs jq. Line 2 is left out when Claude Code sends no rate_limits (e.g. signed in with an API key).

input=$(cat)
j() { printf '%s' "$input" | jq -r "$1" 2>/dev/null; }

model=$(j '.model.display_name // .model.id // "?"')
dir=$(j '.workspace.current_dir // .workspace.project_dir // .cwd // empty')
[ -z "$dir" ] && dir=$PWD
ctx=$(j '.context_window.used_percentage // empty')

# colours (ANSI)
dim=$'\e[2m'; rst=$'\e[0m'; cyan=$'\e[36m'; green=$'\e[32m'; yellow=$'\e[33m'; mag=$'\e[35m'; red=$'\e[31m'

folder=$(basename "$dir")
branch=$(git -C "$dir" symbolic-ref --short -q HEAD 2>/dev/null || git -C "$dir" rev-parse --short HEAD 2>/dev/null)

line1="${cyan}${model}${rst} ${dim}│${rst} ${folder}"
[ -n "$branch" ] && line1+=" ${dim}│${rst} ${mag}⎇ ${branch}${rst}"
if [ -n "$ctx" ]; then
  pct=${ctx%.*}; col=$green
  [ "${pct:-0}" -ge 60 ] && col=$yellow
  [ "${pct:-0}" -ge 85 ] && col=$red
  line1+=" ${dim}│${rst} ${col}ctx ${pct}%${rst}"
fi

# Plan limits: Claude Code sends rate_limits.{five_hour,seven_day}.{used_percentage,resets_at (epoch s)}.
until_reset() {   # "2h 13m" / "3d 4h" / "45m"
  local s=$(( $1 - $(date +%s) )); [ "$s" -lt 0 ] && s=0
  local d=$(( s / 86400 )) h=$(( s % 86400 / 3600 )) m=$(( s % 3600 / 60 ))
  if [ "$d" -gt 0 ]; then printf '%dd %dh' "$d" "$h"; elif [ "$h" -gt 0 ]; then printf '%dh %dm' "$h" "$m"; else printf '%dm' "$m"; fi
}
bar() {   # 10-cell battery bar for $1 (0-100) left
  local n=$(( ($1 + 5) / 10 )) i out=""
  for i in 1 2 3 4 5 6 7 8 9 10; do [ "$i" -le "$n" ] && out+="█" || out+="░"; done
  printf '%s' "$out"
}
limit() {   # $1 label, $2 jq key, $3 clock format for the reset time
  local used at left col
  used=$(j ".rate_limits.$2.used_percentage // empty"); at=$(j ".rate_limits.$2.resets_at // empty")
  [ -z "$used" ] && return
  used=${used%.*}; left=$(( 100 - used )); [ "$left" -lt 0 ] && left=0
  col=$green; [ "$left" -le 40 ] && col=$yellow; [ "$left" -le 15 ] && col=$red
  printf '%s %s%s %d/100 left%s' "$1" "$col" "$(bar "$left")" "$left" "$rst"
  [ -n "$at" ] && printf ' %s· resets in %s (%s)%s' "$dim" "$(until_reset "$at")" "$(date -d "@$at" +"$3")" "$rst"
}
five=$(limit "5h" five_hour "%H:%M"); week=$(limit "week" seven_day "%a %H:%M")
line2=""
[ -n "$five" ] && line2="$five"
[ -n "$week" ] && line2+="${line2:+ ${dim}│${rst} }$week"

printf '%s\n' "$line1"
[ -n "$line2" ] && printf '%s\n' "$line2"
