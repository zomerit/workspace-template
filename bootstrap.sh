#!/usr/bin/env bash
# bootstrap.sh — create a new project workspace from the workspace + web templates.
#
# The api app is intentionally NOT bootstrapped here: a project starts in the design
# stage with no backend. The api is added later, when the project migrates from design
# to build (pass the api-template dir as the optional 3rd arg to bootstrap it then).
#
# Usage: ./bootstrap.sh <project-dir> <web-template-dir> [api-template-dir]
#
# Example (clone templates once, then bootstrap any number of projects):
#   git clone https://github.com/zomerit/workspace-template.git ~/templates/workspace-template
#   git clone https://github.com/zomerit/web-template.git       ~/templates/web-template
#
#   ~/templates/workspace-template/bootstrap.sh ~/my-project ~/templates/web-template
set -euo pipefail

TARGET="${1:?Usage: $0 <project-dir> <web-template-dir> [api-template-dir]}"
WEB_TMPL="${2:?Usage: $0 <project-dir> <web-template-dir> [api-template-dir]}"
API_TMPL="${3:-}"   # optional — only bootstrapped at the design→build transition
TMPL="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(git -C "$TMPL" describe --tags --exact-match 2>/dev/null || git -C "$TMPL" describe --tags --abbrev=0 2>/dev/null || git -C "$TMPL" rev-parse --short HEAD)"

mkdir -p "$TARGET"

# Install workspace root files (exclude template-maintenance scripts)
git -C "$TMPL" ls-files | while IFS= read -r f; do
  case "$f" in
    bootstrap.sh|create-project.sh|upgrade.sh|.templateignore|.base-version|LICENSE|CONTRIBUTING.md|SECURITY.md|CODE_OF_CONDUCT.md|README.md) continue ;;
  esac
  mkdir -p "$TARGET/$(dirname "$f")"
  cp "$TMPL/$f" "$TARGET/$f"
done

# Bootstrap web/ — always. Bootstrap api/ only when an api-template dir was passed
# (the design→build transition). The project key is the bootstrap folder name, and the
# api bootstrap uses it for the per-project role + database in DATABASE_URL.
"$WEB_TMPL/bootstrap.sh" "$TARGET/web"
if [[ -n "$API_TMPL" ]]; then
  [[ -d "$API_TMPL" ]] || { echo "Error: api-template not found at $API_TMPL"; exit 1; }
  PROJECT_KEY="$(basename "$TARGET")" "$API_TMPL/bootstrap.sh" "$TARGET/api"
fi

# Write template versions into package.json (single source of truth). api is included
# only if it was bootstrapped.
python3 - <<PYEOF
import json, os

pkg_path = "$TARGET/package.json"
with open(pkg_path) as f:
    pkg = json.load(f)

versions = {
    "workspace": "$VERSION",
    "web":       open("$TARGET/web/.base-version").read().strip(),
}
api_base = "$TARGET/api/.base-version"
if os.path.exists(api_base):
    versions["api"] = open(api_base).read().strip()

pkg["templateVersions"] = versions

# npm workspaces must only list dirs that exist, or npm install errors. api/ is absent
# until the design-to-build transition bootstraps it (which re-adds "api" here).
pkg["workspaces"] = [w for w in ["web", "api"] if os.path.isdir(os.path.join("$TARGET", w))]

with open(pkg_path, "w") as f:
    json.dump(pkg, f, indent=2)
    f.write("\n")
PYEOF

# Record workspace version so upgrade.sh and the Sapilon API can track it
echo "$VERSION" > "$TARGET/.base-version"

echo ""
echo "Bootstrapped $TARGET"
echo "  workspace : $VERSION"
echo "  web       : $(cat "$TARGET/web/.base-version")"
[[ -f "$TARGET/api/.base-version" ]] && echo "  api       : $(cat "$TARGET/api/.base-version")"
echo ""
echo "Next steps:"
echo "  cd $TARGET"
echo "  1. Edit CLAUDE.md      — set project name + description"
echo "  2. Edit package.json   — set \"name\" field"
echo "  3. Edit web/index.html — set <title>"
echo "  4. npm install"
echo "  git init && git add . && git commit -m 'initial commit'"
echo ""
echo "  (api/ is added later, at the design→build transition)"
