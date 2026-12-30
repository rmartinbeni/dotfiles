#!/bin/sh
# Status line for Claude Code: folder, Git branch, model and context used
command -v jq >/dev/null 2>&1 || exit 0
input=$(cat)
field() { printf '%s' "$input" | jq -r "$1 // empty"; }
color() { printf '\033[38;5;%sm%s\033[0m' "$1" "$2"; }

dir=$(field .workspace.current_dir)
model=$(field .model.display_name)
used=$(field '.context_window.used_percentage | numbers | floor')
branch=$(git -C "${dir:-.}" branch --show-current 2>/dev/null)

# Same colors as Starship
color 39 "${dir##*/}"
[ -n "$branch" ] && printf ' %s' "$(color 76 "$branch")"
[ -n "$model" ] && printf ' · %s' "$model"
if [ -n "$used" ]; then
  level=76
  [ "$used" -ge 60 ] && level=178
  [ "$used" -ge 80 ] && level=196
  printf ' · %s' "$(color "$level" "$used% context")"
fi
echo
