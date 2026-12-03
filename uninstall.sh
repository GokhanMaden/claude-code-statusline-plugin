#!/usr/bin/env bash
# Removes the statusline and restores the statusLine setting that existed
# before installation (or deletes the key if there was none).
set -eu

CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
DEST="$CLAUDE_DIR/statusline"
SETTINGS="$CLAUDE_DIR/settings.json"
BACKUP="$SETTINGS.statusline-backup"

command -v jq >/dev/null 2>&1 || { echo "error: jq is required (brew install jq)" >&2; exit 1; }

if [ -f "$SETTINGS" ]; then
  current=$(jq -r '.statusLine.command // empty' "$SETTINGS")
  if [ "$current" = "$DEST/statusline.sh" ]; then
    tmp="$SETTINGS.tmp.$$"
    if [ -f "$BACKUP" ] && jq -e '.statusLine' "$BACKUP" >/dev/null 2>&1; then
      jq --slurpfile b "$BACKUP" '.statusLine = $b[0].statusLine' "$SETTINGS" >"$tmp"
      echo "Restored your previous statusLine setting."
    else
      jq 'del(.statusLine)' "$SETTINGS" >"$tmp"
      echo "Removed the statusLine setting."
    fi
    mv "$tmp" "$SETTINGS"
  else
    echo "settings.json does not point at this statusline; leaving it alone."
  fi
fi

rm -f "$BACKUP"
rm -rf "$DEST"
echo "Uninstalled."
