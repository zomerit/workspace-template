#!/usr/bin/env bash
# PostToolUse hook: format the edited file with Prettier.
# Receives the tool-call JSON on stdin; formats only supported source extensions.
set -euo pipefail

file="$(jq -r '.tool_input.file_path // empty')"
[ -z "$file" ] && exit 0
[ -f "$file" ] || exit 0

case "$file" in
  *.ts|*.tsx|*.js|*.jsx|*.json|*.css|*.md)
    npx prettier --write "$file" >/dev/null 2>&1 || true
    ;;
esac
