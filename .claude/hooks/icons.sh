#!/usr/bin/env bash
# PostToolUse hook: keep the generated icon registries honest.
#
# src/icons.ts and src/_internal/components/ui/icons.ts are generated from actual
# `@/icons` imports by src/_internal/scripts/extract-icons.ts. A hand-written path
# still typechecks and still renders — it just draws the wrong glyph — so nothing
# downstream catches it. This hook re-runs the generator whenever an edit could
# have changed what belongs in those registries, and reports the generator's own
# error (exit 2) when an icon name doesn't exist in Material Symbols.
set -uo pipefail

file="$(jq -r '.tool_input.file_path // empty')"
[ -z "$file" ] && exit 0

case "$file" in
  *.ts | *.tsx) ;;
  *) exit 0 ;;
esac

# Normalise to an absolute path so the app-relative match below is reliable.
dir="$(cd "$(dirname "$file")" 2>/dev/null && pwd)" || exit 0
file="$dir/$(basename "$file")"

# Walk up to the app root — the directory owning the icon generator.
app=""
while [ "$dir" != "/" ]; do
  if [ -f "$dir/src/_internal/scripts/extract-icons.ts" ]; then
    app="$dir"
    break
  fi
  dir="$(dirname "$dir")"
done
[ -z "$app" ] && exit 0
grep -q '"icons:generate"' "$app/package.json" 2>/dev/null || exit 0

case "${file#"$app"/}" in
  # A generated registry was edited by hand — overwrite it from source.
  src/icons.ts | src/_internal/components/ui/icons.ts) ;;
  # Any other file: only worth regenerating if it imports icons.
  *) grep -qE "from '(@/icons|@internal/ui/icons)'" "$file" 2>/dev/null || exit 0 ;;
esac

if ! out="$(cd "$app" && npm run --silent icons:generate 2>&1)"; then
  {
    echo "icons:generate failed in ${app##*/}/ — the icon registries were NOT updated."
    echo "Icon names must exist in Material Symbols (rounded); never hand-write an SVG path."
    echo "$out"
  } >&2
  exit 2
fi
