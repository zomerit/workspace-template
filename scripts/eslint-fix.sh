#!/usr/bin/env bash
# Auto-fix the fixable lint problems (chiefly unused imports) on the given files.
# Run by lint-staged on pre-commit, so generated code never accumulates dead imports.
#
# ESLint 9 flat config resolves `eslint.config.js` from the CWD, not from the linted file, so in
# this workspace each file has to be linted from its own package root (api/, web/). Files under a
# directory with no eslint config are skipped.
#
# NEVER fails the commit: unfixable problems are printed and left alone. Commits here are also
# made programmatically, and a pre-commit hook that can block them would fail those runs instead
# of just reporting a lint problem. `npm run lint` is the gate; this is only the fixer.
set -uo pipefail

[ "$#" -eq 0 ] && exit 0
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Pair each file with the nearest ancestor directory holding an eslint.config.* — "<dir>\t<file>",
# so the list can be grouped with plain sort/awk (no bash 4 associative arrays; macOS ships 3.2).
pairs=""
for file in "$@"; do
  [ -f "$file" ] || continue
  abs="$(cd "$(dirname "$file")" && pwd)/$(basename "$file")"
  dir="$(dirname "$abs")"
  while :; do
    if compgen -G "$dir/eslint.config.*" >/dev/null; then
      pairs="${pairs}${dir}	${abs}
"
      break
    fi
    [ "$dir" = "$root" ] || [ "$dir" = "/" ] && break
    dir="$(dirname "$dir")"
  done
done
[ -z "$pairs" ] && exit 0

while IFS= read -r dir; do
  [ -z "$dir" ] && continue
  files="$(printf '%s' "$pairs" | awk -F'\t' -v d="$dir" '$1 == d { print $2 }')"
  # shellcheck disable=SC2086 # word splitting is the point: $files is a newline-separated list
  (cd "$dir" && npx eslint --fix --no-warn-ignored $files) || true
done <<< "$(printf '%s' "$pairs" | cut -f1 | sort -u)"

exit 0
