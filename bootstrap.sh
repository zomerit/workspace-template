#!/usr/bin/env bash
# bootstrap.sh — create a new project workspace from all three templates.
# Usage: ./bootstrap.sh <project-dir> <api-template-dir> <web-template-dir>
#
# Example (clone templates once, then bootstrap any number of projects):
#   git clone git@github.com:farhadjalali/workspace-template.git ~/templates/workspace-template
#   git clone git@github.com:farhadjalali/api-template.git       ~/templates/api-template
#   git clone git@github.com:farhadjalali/web-template.git       ~/templates/web-template
#
#   ~/templates/workspace-template/bootstrap.sh ~/my-project \
#     ~/templates/api-template ~/templates/web-template
set -euo pipefail

TARGET="${1:?Usage: $0 <project-dir> <api-template-dir> <web-template-dir>}"
API_TMPL="${2:?Usage: $0 <project-dir> <api-template-dir> <web-template-dir>}"
WEB_TMPL="${3:?Usage: $0 <project-dir> <api-template-dir> <web-template-dir>}"
TMPL="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(git -C "$TMPL" describe --tags --exact-match 2>/dev/null || git -C "$TMPL" describe --tags --abbrev=0 2>/dev/null || git -C "$TMPL" rev-parse --short HEAD)"

mkdir -p "$TARGET"

# Install workspace root files (exclude template-maintenance scripts)
git -C "$TMPL" ls-files | while IFS= read -r f; do
  case "$f" in
    bootstrap.sh|create-project.sh|upgrade.sh|.templateignore|.base-version|README.md) continue ;;
  esac
  mkdir -p "$TARGET/$(dirname "$f")"
  cp "$TMPL/$f" "$TARGET/$f"
done

# Bootstrap api/ and web/
"$API_TMPL/bootstrap.sh" "$TARGET/api"
"$WEB_TMPL/bootstrap.sh" "$TARGET/web"

# Write all template versions into package.json (single source of truth)
python3 - <<PYEOF
import json

pkg_path = "$TARGET/package.json"
with open(pkg_path) as f:
    pkg = json.load(f)

pkg["templateVersions"] = {
    "workspace": "$VERSION",
    "api":       open("$TARGET/api/.base-version").read().strip(),
    "web":       open("$TARGET/web/.base-version").read().strip(),
}

with open(pkg_path, "w") as f:
    json.dump(pkg, f, indent=2)
    f.write("\n")
PYEOF

# Record workspace version so upgrade.sh and the Sapilon API can track it
echo "$VERSION" > "$TARGET/.base-version"

echo ""
echo "Bootstrapped $TARGET"
echo "  workspace : $VERSION"
echo "  api       : $(cat "$TARGET/api/.base-version")"
echo "  web       : $(cat "$TARGET/web/.base-version")"
echo ""
echo "Next steps:"
echo "  cd $TARGET"
echo "  1. Edit CLAUDE.md      — set project name + description"
echo "  2. Edit package.json   — set \"name\" field"
echo "  3. Edit web/index.html — set <title>"
echo "  4. Edit api/.env       — fill in secrets (created from api/.env.sample)"
echo "  5. npm install"
echo "  git init && git add . && git commit -m 'initial commit'"
