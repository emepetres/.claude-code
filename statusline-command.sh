#!/usr/bin/env bash
# Status line: <tokens>k (<pct>%) <model> 🌿 <branch>
input=$(cat)

IFS=$'\x1f' read -r model pct tokens dir < <(echo "$input" | jq -r '
  (.context_window // {}) as $c
  | ($c.current_usage // null) as $u
  | (if $u then (($u.input_tokens // 0) + ($u.cache_creation_input_tokens // 0) + ($u.cache_read_input_tokens // 0))
     elif ($c.used_percentage != null and $c.context_window_size != null) then ($c.used_percentage * $c.context_window_size / 100)
     else "" end) as $t
  | [ (.model.display_name // "unknown"),
      ($c.used_percentage // "" | tostring),
      ($t | tostring),
      (.workspace.current_dir // .cwd // "") ] | join("\u001f")' | tr -d '\r')

branch=""
if [ -n "$dir" ] && [ -d "$dir" ]; then
  branch=$(git -C "$dir" --no-optional-locks symbolic-ref --short -q HEAD 2>/dev/null \
    || git -C "$dir" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
fi

if [ -n "$tokens" ]; then
  ctx=$(awk -v t="$tokens" 'BEGIN { printf "%.1fk", t / 1000 }')
else
  ctx="--"
fi
if [ -n "$pct" ]; then
  pct_s=$(awk -v p="$pct" 'BEGIN { printf "%.0f%%", p }')
else
  pct_s="--"
fi

# Truecolor (RGB) codes: the status line renderer didn't show the 9x or 256-color codes
YELLOW_BOLD=$'\e[1m\e[38;2;255;215;0m'; GRAY=$'\e[38;2;128;128;128m'; BLUE=$'\e[34m'; RESET=$'\e[0m'; GREEN=$'\e[38;2;144;238;144m'

out="${YELLOW_BOLD}${ctx}${RESET} ${GRAY}(${pct_s})${RESET} ${BLUE}${model}${RESET}"
[ -n "$branch" ] && out="$out 🌿 ${GREEN}${branch}${RESET}"
printf '%s' "$out"
