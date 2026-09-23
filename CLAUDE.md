# Project Name

Brief description of the project.

## Architecture

- **`web/`** — React 19 + TypeScript + Vite frontend
- **`api/`** — Express 5 + TypeScript

## Key conventions

@.claude/agent.md

Each app keeps its own conventions beside its code — `web/.claude/web.md`, `api/.claude/api.md`
and, when the project has an iOS app, `ios/.claude/ios.md` — imported by that app's `CLAUDE.md`,
so Claude Code loads them when it reads a file in that folder. They arrive with platform updates;
don't edit them here. The Studio Agent receives the same docs, pinned to the project's platform
version.
