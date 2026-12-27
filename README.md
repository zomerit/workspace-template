# workspace-template

Root scaffold for a project workspace that uses `api-template` + `web-template`.

## What's included

| Path                  | Purpose                                                          |
| --------------------- | ---------------------------------------------------------------- |
| `create-project.sh`   | **One-command project creator** — bootstrap a named+id workspace |
| `bootstrap.sh`        | Low-level: install this template into an existing target dir     |
| `upgrade.sh`          | 3-way merge sync (works for all three template layers)           |
| `package.json`        | npm workspaces (`api`, `web`) + dev scripts                      |
| `.gitignore`          | Comprehensive monorepo ignore rules                              |
| `.prettierrc`         | Shared formatter config                                          |
| `.vscode/`            | Editor settings + tasks                                          |
| `CLAUDE.md`           | Claude Code instructions (edit per project)                      |
| `.claude/web.md`      | Web conventions (force-replaced on upgrade)                      |
| `.claude/api.md`      | API conventions (force-replaced on upgrade)                      |
| `.claude/agent.md`    | Agent conventions                                                |
| `.claude/launch.json` | Claude Code debugger launch configs                              |

---

## Quick start — create a new project

Clone all three templates once (keep them as long-lived local sources):

```bash
git clone https://github.com/zomerit/workspace-template.git ~/templates/workspace-template
git clone https://github.com/zomerit/api-template.git       ~/templates/api-template
git clone https://github.com/zomerit/web-template.git       ~/templates/web-template
```

Create a project:

```bash
~/templates/workspace-template/create-project.sh my-app ~/projects
```

That's it. The result:

```
~/projects/
└── my-app-a1b2c3d4/           ← <name>-<8-hex-id>
    ├── .project-id             ← a1b2c3d4
    ├── .project-name           ← my-app
    ├── .base-version           ← workspace-template version
    ├── upgrade.sh
    ├── CLAUDE.md               ← edit: project name + description
    ├── package.json            ← edit: "name" field
    ├── .gitignore
    ├── .prettierrc
    ├── .vscode/
    ├── .claude/
    ├── api/                    ← from api-template
    │   └── .base-version
    └── web/                    ← from web-template
        └── .base-version
```

The folder is already a git repo with an initial commit.

### Folder naming: `<name>-<id>`

`my-app-a1b2c3d4` — the name is human-readable, the ID is unique and stable.

- **Name** — kebab-case, what you call the project
- **ID** — 8 lowercase hex chars (`openssl rand -hex 4`), written to `.project-id`
- The ID can serve as a reference key in databases, config files, or CI pipelines

### Template auto-detection

`create-project.sh` looks for `api-template` and `web-template` as siblings of itself.
If you cloned everything to `~/templates/`, it finds them with no extra arguments.
Override with env vars if your layout differs:

```bash
API_TEMPLATE_DIR=~/code/api-template \
WEB_TEMPLATE_DIR=~/code/web-template \
  ~/templates/workspace-template/create-project.sh my-app ~/projects
```

---

## Customize after creation

| File                  | What to change                                                  |
| --------------------- | --------------------------------------------------------------- |
| `CLAUDE.md`           | Project name + description                                      |
| `package.json`        | `"name"` field                                                  |
| `web/index.html`      | `<title>`                                                       |
| `api/.env`            | Copy from `api/.env.sample`; set `DATABASE_URL`, `PROJECT_NAME` |
| `.claude/launch.json` | Adjust ports if needed (defaults: web=5173, api=3400)           |

---

## Upgrade an existing project

Pull each template, run the sync script once per layer:

```bash
cd ~/templates/workspace-template && git pull
cd ~/templates/api-template       && git pull
cd ~/templates/web-template       && git pull

cd ~/projects/my-app-a1b2c3d4
./upgrade.sh .    ~/templates/workspace-template v2.44   # root files
./upgrade.sh api/ ~/templates/api-template       v2.44   # backend
./upgrade.sh web/ ~/templates/web-template       v2.44   # frontend
```

Releases are **lockstep**: all three templates carry the same platform tag, so
pass the one version to all three layers.

`src/_internal/` and `.claude/*.md` are always replaced wholesale.
All other files are 3-way merged — conflicts only surface on genuine overlap.

## Contributing

Bug reports and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md) for how
these templates are built and merged downstream, [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)
for how we treat each other, and [SECURITY.md](SECURITY.md) for reporting a vulnerability
privately.

## License

Open source under the [Apache License 2.0](LICENSE).

**You own what you build.** Scaffold anything from this template, including
commercial and closed-source products. You own your project, there is no
source-disclosure obligation, no limit on how you use or sell it, and no
attribution required in your app's UI. That grant is perpetual and irrevocable
for the version you received.

**You can build on the template itself too.** Fork it, change it, and publish
or sell your version under a name of your own. The license doesn't cover the
Zomerit name or logo.

Versions v2.148 to v2.150 came with an extra rule against redistributing the
template as a template. That rule is gone, for those versions too: every
version published here may be used under the Apache License 2.0. No warranty.
