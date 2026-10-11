#!/usr/bin/env bash
# upgrade.sh — sync a workspace folder from a template via recorded-base 3-way merge.
# Run from the workspace root.
#
# Usage: <upgrade.sh> <target-dir> <template-clone> <new-ref>
#
# Examples:
#   ~/templates/workspace-template/upgrade.sh .    ~/templates/workspace-template v1.1
#   ~/templates/workspace-template/upgrade.sh api/ ~/templates/api-template       v1.1
#   ~/templates/workspace-template/upgrade.sh web/ ~/templates/web-template       v1.1
#
# Base version source:
#   .  (workspace root) → package.json templateVersions.workspace
#   api/ or web/        → <target>/.base-version  (written by their bootstrap.sh)
#
# Never replaces or deletes a file the project changed since OLD: text is 3-way merged, and a
# changed binary, or a changed file the template deletes, stays as it is — printed as `KEPT: <path>`.
set -euo pipefail

TARGET="${1%/}"   # normalise: strip trailing slash
TEMPLATE="$2"     # local clone of the template repo (read-only)
NEW="$3"          # new tag or SHA to upgrade to, e.g. v1.1

git -C "$TEMPLATE" fetch --tags --quiet || true

# ── resolve base version ──────────────────────────────────────────────────────

if [[ "$TARGET" == "." || "$TARGET" == "" ]]; then
  # Workspace root: base version lives in package.json
  PKG="$(pwd)/package.json"
  [[ -f "$PKG" ]] || { echo "No package.json found — run from the workspace root."; exit 1; }
  OLD="$(python3 -c "import json; print(json.load(open('$PKG')).get('templateVersions',{}).get('workspace',''))")"
  [[ -n "$OLD" ]] || { echo "templateVersions.workspace not found in package.json"; exit 1; }
  TARGET_DIR="."
else
  # Subdirectory (api/ or web/): base version in <target>/.base-version
  BASE_FILE="$TARGET/.base-version"
  [[ -f "$BASE_FILE" ]] || { echo "Missing $BASE_FILE — was $TARGET bootstrapped from the template?"; exit 1; }
  OLD="$(cat "$BASE_FILE")"
  TARGET_DIR="$TARGET"
fi

IGNORE_FILE="$TARGET_DIR/.templateignore"

is_ignored() {
  [[ -f "$IGNORE_FILE" ]] || return 1
  while IFS= read -r p; do [[ -n "$p" && "$1" == $p ]] && return 0; done < "$IGNORE_FILE"
  return 1
}

# True while the project's file is byte-for-byte what the template shipped at OLD — the only
# state in which the template may replace or delete it. Anything else is the project's own work
# (an icon made on the Icons page, a rewritten manifest): it is kept and printed as `KEPT: <path>`.
# `--no-filters` hashes the bytes on disk, not what the project's LFS/eol filters would store.
# Usage: is_pristine <path in the project> [<path at OLD>, when the template renamed it]
is_pristine() {
  [[ -f "$TARGET_DIR/$1" ]] || return 1
  local shipped
  shipped="$(git -C "$TEMPLATE" rev-parse --verify --quiet "$OLD:${2:-$1}")" || return 1
  [[ "$(git hash-object --no-filters "$TARGET_DIR/$1")" == "$shipped" ]]
}

# ── 3-way merge ───────────────────────────────────────────────────────────────

git -C "$TEMPLATE" diff --name-status "$OLD" "$NEW" | while IFS=$'\t' read -r status f rest; do
  from="$f"
  # renames (Rxx old new): an untouched file just moves; one the project changed moves with
  # the rename and takes the template's edit as a merge at its new path
  if [[ "$status" == R* ]]; then
    f="$rest"; status="A"
    if is_ignored "$from"; then :
    elif [[ "$from" == src/_internal/* || "$from" == _internal/* ]] || is_pristine "$from"; then rm -f "$TARGET_DIR/$from"
    elif [[ -e "$TARGET_DIR/$from" && ! -e "$TARGET_DIR/$f" ]]; then
      mkdir -p "$TARGET_DIR/$(dirname "$f")"; mv "$TARGET_DIR/$from" "$TARGET_DIR/$f"; status="M"
    elif [[ -e "$TARGET_DIR/$from" ]]; then echo "KEPT: $from"
    fi
  fi
  is_ignored "$f" && continue

  # _internal: always take the template's version wholesale (never merged)
  if [[ "$f" == src/_internal/* || "$f" == _internal/* ]]; then
    if [[ "$status" == "D" ]]; then rm -f "$TARGET_DIR/$f"
    else mkdir -p "$TARGET_DIR/$(dirname "$f")"; git -C "$TEMPLATE" show "$NEW:$f" > "$TARGET_DIR/$f"; fi
    continue
  fi

  case "$status" in
    D) if is_pristine "$f"; then rm -f "$TARGET_DIR/$f"
       elif [[ -e "$TARGET_DIR/$f" ]]; then echo "KEPT: $f"; fi ;;
    A) mkdir -p "$TARGET_DIR/$(dirname "$f")"
       [[ -e "$TARGET_DIR/$f" ]] || git -C "$TEMPLATE" show "$NEW:$f" > "$TARGET_DIR/$f" ;;
    M|T) # binaries show '-' in numstat and can't be merged: the template's copy replaces only its own
         if git -C "$TEMPLATE" diff --numstat "$OLD" "$NEW" -- "$f" | grep -q '^-'; then
           if [[ ! -e "$TARGET_DIR/$f" ]] || is_pristine "$f" "$from"; then git -C "$TEMPLATE" show "$NEW:$f" > "$TARGET_DIR/$f"
           else echo "KEPT: $f"; fi
           continue
         fi
         base=$(mktemp); theirs=$(mktemp)
         git -C "$TEMPLATE" show "$OLD:$from" > "$base" 2>/dev/null || :
         git -C "$TEMPLATE" show "$NEW:$f" > "$theirs" 2>/dev/null || :
         if [[ ! -e "$TARGET_DIR/$f" ]]; then cp "$theirs" "$TARGET_DIR/$f"
         else git merge-file "$TARGET_DIR/$f" "$base" "$theirs" || echo "CONFLICT: $f"; fi
         rm -f "$base" "$theirs" ;;
  esac
done

# ── untrack generated output ─────────────────────────────────────────────────
# Playwright's output was once missing from the root .gitignore, so projects committed it on
# every e2e run. The merge above adds the ignore lines; files already in the index stay tracked
# regardless, so drop them from it here. Idempotent — a no-op once they're gone.

# The workspace root only — a platform update passes it as an absolute path, not `.`.
ROOT="$(git -C "$TARGET_DIR" rev-parse --show-toplevel 2>/dev/null || true)"
if [[ -n "$ROOT" && "$(cd "$TARGET_DIR" && pwd -P)" == "$(cd "$ROOT" && pwd -P)" ]]; then
  git -C "$ROOT" rm -r --cached --quiet --ignore-unmatch -- test-results playwright-report blob-report || true
fi

# ── record new version ────────────────────────────────────────────────────────

if [[ "$TARGET" == "." || "$TARGET" == "" ]]; then
  python3 - <<PYEOF
import json
with open("package.json") as f:
    pkg = json.load(f)
pkg.setdefault("templateVersions", {})["workspace"] = "$NEW"
with open("package.json", "w") as f:
    json.dump(pkg, f, indent=2)
    f.write("\n")
PYEOF
else
  echo "$NEW" > "$TARGET/.base-version"
fi

echo "Done. Resolve any 'CONFLICT:' lines above, then commit."
