#!/usr/bin/env bash
# create-project.sh — bootstrap a new project from all three templates.
#
# Usage:
#   ./create-project.sh <project-name> [projects-dir]
#
# Env vars (all optional — args and sibling-detection take priority):
#   PROJECTS_DIR       — where projects are created  (default: ~/projects)
#   API_TEMPLATE_DIR   — api-template clone path     (default: sibling of this repo)
#   WEB_TEMPLATE_DIR   — web-template clone path     (default: sibling of this repo)
#
# Examples:
#   ./create-project.sh my-app
#   ./create-project.sh my-app ~/dev
#   PROJECTS_DIR=~/dev ./create-project.sh my-app
#
# Folder name: <project-name>-<8-hex-id>  e.g. my-app-a1b2c3d4
# Project identity is stored in package.json (name, projectId, templateVersions).
set -euo pipefail

# ── args ─────────────────────────────────────────────────────────────────────

RAW_NAME="${1:?Usage: $0 <project-name> [projects-dir]}"

# Normalise to kebab-case
NAME="$(echo "$RAW_NAME" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]/-/g; s/-\+/-/g; s/^-//; s/-$//')"
[[ -n "$NAME" ]] || { echo "Invalid project name: $RAW_NAME"; exit 1; }

PROJECTS_DIR="${2:-${PROJECTS_DIR:-$HOME/projects}}"
PROJECTS_DIR="${PROJECTS_DIR/#\~/$HOME}"   # expand ~ manually (safe in all shells)

# ── template discovery ───────────────────────────────────────────────────────

TMPL="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SIBLING_DIR="$(dirname "$TMPL")"

API_TMPL="${API_TEMPLATE_DIR:-$SIBLING_DIR/api-template}"
WEB_TMPL="${WEB_TEMPLATE_DIR:-$SIBLING_DIR/web-template}"

for label in "api-template:$API_TMPL" "web-template:$WEB_TMPL"; do
  tname="${label%%:*}"; tpath="${label##*:}"
  [[ -d "$tpath" ]] || {
    echo "Error: $tname not found at $tpath"
    echo "Clone it first:  git clone git@github.com:farhadjalali/${tname}.git $tpath"
    exit 1
  }
done

# ── generate ID ──────────────────────────────────────────────────────────────

PROJECT_ID="$(openssl rand -hex 4)"
FOLDER_NAME="${NAME}-${PROJECT_ID}"
TARGET="${PROJECTS_DIR}/${FOLDER_NAME}"

echo "Creating project: $FOLDER_NAME"
echo "  Location : $TARGET"
echo "  Templates: $TMPL"
echo "             $API_TMPL"
echo "             $WEB_TMPL"
echo ""

mkdir -p "$PROJECTS_DIR"

# ── bootstrap ────────────────────────────────────────────────────────────────

"$TMPL/bootstrap.sh" "$TARGET" "$API_TMPL" "$WEB_TMPL"

# ── write project identity into package.json ─────────────────────────────────

python3 - <<PYEOF
import json

pkg_path = "$TARGET/package.json"
with open(pkg_path) as f:
    pkg = json.load(f)

pkg["name"]      = "$NAME"
pkg["projectId"] = "$PROJECT_ID"
# templateVersions already written by bootstrap.sh — just ensure name/id are set
with open(pkg_path, "w") as f:
    json.dump(pkg, f, indent=2)
    f.write("\n")
PYEOF

# ── git init ─────────────────────────────────────────────────────────────────

git -C "$TARGET" init --quiet
git -C "$TARGET" add .
git -C "$TARGET" commit --quiet -m "initial commit (bootstrapped from templates)"

# ── summary ──────────────────────────────────────────────────────────────────

echo ""
echo "✓ Project ready: $TARGET"
echo ""
echo "  Name : $NAME"
echo "  ID   : $PROJECT_ID"
echo "  Path : $TARGET"
echo ""
echo "Customize:"
echo "  $TARGET/CLAUDE.md      ← set project name + description"
echo "  $TARGET/package.json   ← already has name + projectId + templateVersions"
echo "  $TARGET/web/index.html ← set <title>"
echo "  $TARGET/api/.env       ← copy from api/.env.sample, set DATABASE_URL + PROJECT_NAME=$NAME"
