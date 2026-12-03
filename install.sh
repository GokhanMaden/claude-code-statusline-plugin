#!/usr/bin/env bash
# Installs the Claude Code statusline.
#   curl -fsSL https://raw.githubusercontent.com/GokhanMaden/claude-code-statusline-plugin/main/install.sh | bash
# Copies the script to ~/.claude/statusline/ and sets "statusLine" in
# ~/.claude/settings.json (backing the file up first). Nothing else is touched.
set -eu

REPO="GokhanMaden/claude-code-statusline-plugin"
REF="${CLAUDE_STATUSLINE_REF:-main}"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
DEST="$CLAUDE_DIR/statusline"
SETTINGS="$CLAUDE_DIR/settings.json"
BACKUP="$SETTINGS.statusline-backup"

say() { printf '%s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

command -v jq >/dev/null 2>&1 || die "jq is required. Install it with: brew install jq"

mkdir -p "$DEST"

# Use local files when run from a checkout, otherwise download.
src_dir=""
case "${BASH_SOURCE[0]:-}" in
  */*) src_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd) ;;
esac
for f in statusline.sh uninstall.sh; do
  if [ -n "$src_dir" ] && [ -f "$src_dir/$f" ]; then
    cp "$src_dir/$f" "$DEST/$f"
  else
    curl -fsSL "https://raw.githubusercontent.com/$REPO/$REF/$f" -o "$DEST/$f.tmp" \
      || die "could not download $f"
    mv "$DEST/$f.tmp" "$DEST/$f"
  fi
  chmod +x "$DEST/$f"
done

[ -f "$SETTINGS" ] || printf '{}\n' >"$SETTINGS"
jq -e 'type == "object"' "$SETTINGS" >/dev/null 2>&1 \
  || die "$SETTINGS is not a valid JSON object; fix it and run again"

CMD="$DEST/statusline.sh"
existing=$(jq -r '.statusLine.command // empty' "$SETTINGS")
if [ -n "$existing" ] && [ "$existing" != "$CMD" ]; then
  say "You already have a status line configured:"
  say "  $existing"
  if [ "${CLAUDE_STATUSLINE_FORCE:-}" != "1" ]; then
    if (: </dev/tty) 2>/dev/null; then
      printf 'Replace it? [y/N] ' >/dev/tty
      read -r answer </dev/tty || answer=""
    else
      answer=""
    fi
    case $answer in
      y|Y|yes|YES) ;;
      *) say "Left settings.json unchanged. The script is at $CMD."
         say "Re-run with CLAUDE_STATUSLINE_FORCE=1 to replace without asking."
         exit 0 ;;
    esac
  fi
fi

# Keep the first backup, so reinstalling never overwrites the original.
[ -f "$BACKUP" ] || cp "$SETTINGS" "$BACKUP"

tmp="$SETTINGS.tmp.$$"
jq --arg cmd "$CMD" '.statusLine = {type: "command", command: $cmd}' "$SETTINGS" >"$tmp" \
  && mv "$tmp" "$SETTINGS"

say "Installed: $CMD"
say "Backup:    $BACKUP"
say "Restart Claude Code (or start a new session) to see the status line."
say "Uninstall: $DEST/uninstall.sh"
