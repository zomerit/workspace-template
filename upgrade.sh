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
#   .  (workspace root) → package.json templateVersions.workspace and the root .base-version
#                         (bootstrap.sh writes both; the newer is read, both are advanced)
#   api/ or web/        → <target>/.base-version  (written by their bootstrap.sh)
#
# The workspace root is `.` when run by hand, or its absolute path (a platform update passes that).
#
# Never replaces or deletes a file the project changed since OLD: text is 3-way merged, and a
# changed binary, or a changed file the template deletes, stays as it is — printed as `KEPT: <path>`.
# A file the project deleted stays deleted — printed as `KEPT DELETED: <path>` when the template changed it.
set -euo pipefail

TARGET="${1%/}"   # normalise: strip trailing slash
TEMPLATE="$2"     # local clone of the template repo (read-only)
NEW="$3"          # new tag or SHA to upgrade to, e.g. v1.1

git -C "$TEMPLATE" fetch --tags --quiet || true

# ── resolve base version ──────────────────────────────────────────────────────

TARGET_DIR="${TARGET:-.}"
ROOT="$(git -C "$TARGET_DIR" rev-parse --show-toplevel 2>/dev/null || true)"
AT_GIT_ROOT=""
if [[ -n "$ROOT" && "$(cd "$TARGET_DIR" && pwd -P)" == "$(cd "$ROOT" && pwd -P)" ]]; then AT_GIT_ROOT=1; fi
WORKSPACE_ROOT=""
if [[ "$TARGET_DIR" == "." || -n "$AT_GIT_ROOT" ]]; then WORKSPACE_ROOT=1; fi

if [[ -n "$WORKSPACE_ROOT" ]]; then
  # Workspace root: the version is recorded twice, and an older upgrade.sh advanced only
  # package.json — so the root .base-version can lag behind it. Take the newer of the two
  # (a vN.M tag beats a SHA; a tie goes to package.json).
  PKG="$TARGET_DIR/package.json"
  [[ -f "$PKG" ]] || { echo "No package.json found — run from the workspace root."; exit 1; }
  OLD="$(python3 - "$PKG" "$TARGET_DIR/.base-version" <<'PYEOF'
import json, os, re, sys
recorded = [json.load(open(sys.argv[1])).get("templateVersions", {}).get("workspace", "")]
if os.path.exists(sys.argv[2]):
    recorded.append(open(sys.argv[2]).read().strip())
def order(v):
    m = re.fullmatch(r"v(\d+)\.(\d+)", v)
    return (int(m[1]), int(m[2])) if m else (-1, -1)
print(max((v for v in recorded if v), key=order, default=""))
PYEOF
)"
  [[ -n "$OLD" ]] || { echo "templateVersions.workspace not found in package.json"; exit 1; }
else
  # Subdirectory (api/ or web/): base version in <target>/.base-version
  BASE_FILE="$TARGET/.base-version"
  [[ -f "$BASE_FILE" ]] || { echo "Missing $BASE_FILE — was $TARGET bootstrapped from the template?"; exit 1; }
  OLD="$(cat "$BASE_FILE")"
fi

# Files that stay in the template repo: the ones its bootstrap.sh skips (keep the lists in step) and the
# release notes. An update leaves them alone, also where an earlier one put them in the project.
TEMPLATE_ONLY=(
  bootstrap.sh .templateignore .base-version README.md '.template-notes/*'
  LICENSE CONTRIBUTING.md SECURITY.md CODE_OF_CONDUCT.md
)
if [[ -n "$WORKSPACE_ROOT" ]]; then TEMPLATE_ONLY+=(create-project.sh upgrade.sh)
else TEMPLATE_ONLY+=(.gitignore .upstream-sync scripts/smoke.sh); fi # api/ and web/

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

# True when the project's git history has the file, so that a missing one was deleted. Without a history
# there is no telling, and a missing file counts as deleted too.
project_had() {
  local commit
  commit="$(git -C "$TARGET_DIR" log -1 --format=%h -- "$1" 2>/dev/null)" || return 0
  [[ -n "$commit" ]]
}

# ── 3-way merge ───────────────────────────────────────────────────────────────

git -C "$TEMPLATE" diff --name-status "$OLD" "$NEW" -- . "${TEMPLATE_ONLY[@]/#/:(exclude)}" |
while IFS=$'\t' read -r status f rest; do
  from="$f"
  # renames (Rxx old new): an untouched file just moves; one the project changed moves with
  # the rename and takes the template's edit as a merge at its new path; one it deleted counts as new there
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

  # Not in the project: a new file is copied in, and so is one the project never had, because the template
  # only began to ship it later. A new file that is already there is the project's own, and left alone.
  if [[ "$status" != D && ! -e "$TARGET_DIR/$f" ]]; then
    if [[ "$status" != A ]] && project_had "$f"; then echo "KEPT DELETED: $f"; continue; fi
    mkdir -p "$TARGET_DIR/$(dirname "$f")"; git -C "$TEMPLATE" show "$NEW:$f" > "$TARGET_DIR/$f"
    continue
  fi

  case "$status" in
    D) if is_pristine "$f"; then rm -f "$TARGET_DIR/$f"
       elif [[ -e "$TARGET_DIR/$f" ]]; then echo "KEPT: $f"; fi ;;
    M|T) # binaries show '-' in numstat and can't be merged: the template's copy replaces only its own
         if git -C "$TEMPLATE" diff --numstat "$OLD" "$NEW" -- "$f" | grep -q '^-'; then
           if is_pristine "$f" "$from"; then git -C "$TEMPLATE" show "$NEW:$f" > "$TARGET_DIR/$f"
           else echo "KEPT: $f"; fi
           continue
         fi
         base=$(mktemp); theirs=$(mktemp)
         git -C "$TEMPLATE" show "$OLD:$from" > "$base" 2>/dev/null || :
         git -C "$TEMPLATE" show "$NEW:$f" > "$theirs" 2>/dev/null || :
         git merge-file "$TARGET_DIR/$f" "$base" "$theirs" || echo "CONFLICT: $f"
         rm -f "$base" "$theirs" ;;
  esac
done

# ── untrack generated output ─────────────────────────────────────────────────
# Playwright's output was once missing from the root .gitignore, so projects committed it on
# every e2e run. The merge above adds the ignore lines; files already in the index stay tracked
# regardless, so drop them from it here. Idempotent — a no-op once they're gone.

# The workspace root only — a platform update passes it as an absolute path, not `.`.
if [[ -n "$AT_GIT_ROOT" ]]; then
  git -C "$ROOT" rm -r --cached --quiet --ignore-unmatch -- test-results playwright-report blob-report || true
fi

# ── record new version ────────────────────────────────────────────────────────
# The workspace root advances both records: Zomerit reads the root .base-version first, so
# leaving it behind kept the project reporting — and Live offering — the version it had left.

if [[ -n "$WORKSPACE_ROOT" ]]; then
  python3 - "$TARGET_DIR/package.json" "$NEW" <<'PYEOF'
import json, re, sys
path, new = sys.argv[1:]
with open(path) as f:
    text = f.read()
try:
    pkg = json.loads(text)
except ValueError:
    # The merge left conflict markers, so it is not JSON until they are resolved: change the version in
    # the text and leave the rest alone.
    text = re.sub(r'"templateVersions"\s*:\s*\{[^}]*\}',
                  lambda block: re.sub(r'("workspace"\s*:\s*)"[^"]*"', lambda m: f'{m[1]}"{new}"', block[0]), text)
else:
    pkg.setdefault("templateVersions", {})["workspace"] = new
    text = json.dumps(pkg, indent=2) + "\n"
with open(path, "w") as f:
    f.write(text)
PYEOF
  [[ ! -f "$TARGET_DIR/.base-version" ]] || echo "$NEW" > "$TARGET_DIR/.base-version"
else
  echo "$NEW" > "$TARGET/.base-version"
fi

echo "Done. Resolve any 'CONFLICT:' lines above, then commit."
