#!/bin/bash
# Point Claude Code's status line at the linked script. Only the statusLine key is
# set: the rest of ~/.claude/settings.json is machine-specific and stays out of this repo.
set -euo pipefail

if (( $# > 1 )) || [[ ${1:-} != '' && ${1:-} != --dry-run ]]; then
  echo 'Usage: installer/claude.sh [--dry-run]' >&2
  exit 2
fi
settings=$HOME/.claude/settings.json
want='{"type":"command","command":"~/.claude/statusline.sh","padding":1}'

if command -v jq >/dev/null 2>&1 && [[ -e $settings ]]; then
  if ! jq -e 'type == "object"' "$settings" >/dev/null 2>&1; then
    printf 'Not a JSON object, left untouched: %s\n' "$settings" >&2
    exit 1
  fi
  if jq -e --argjson want "$want" '.statusLine == $want' "$settings" >/dev/null; then
    echo 'Already configured: Claude Code status line'
    exit 0
  fi
fi
if [[ ${1:-} == --dry-run ]]; then
  printf 'Would set statusLine in %s\n' "$settings"
  exit 0
fi

mkdir -p -- "$(dirname -- "$settings")"
[[ -e $settings ]] || echo '{}' > "$settings"
# Render first so a jq failure cannot truncate the file; write in place to keep a symlinked settings file.
updated=$(jq --argjson want "$want" '.statusLine = $want' "$settings")
printf '%s\n' "$updated" > "$settings"
printf 'Configured: Claude Code status line in %s\n' "$settings"
