## General conventions

- **Folder names are always kebab-case** across the entire repo — `web/`, `api/`, `agent/`, feature folders, lib folders, everything. No exceptions regardless of language or layer.

## Checkup custom checks

Checkup runs the npm scripts listed in `checkup.json` at the project root, next to its built-in checks. Each entry becomes a row under **Code**: exit code 0 passes, anything else fails with the end of the output as its finding. When the project gains something that should be judged before Live — a new test suite, a generator whose output must stay current — add an entry. Keep `blocking: true` for checks whose failure means the app is broken; leave it off for advisory ones. Edit the file like any other; it is not protected.

A check's script is one of the project's own, under a new name (`check:…`, `test:…`) — adding, changing or removing those in a `package.json` needs no expert. The platform's scripts (`dev`, `build`, `test`, `lint`, `typecheck`, `db:*`, …), npm lifecycle scripts (`postinstall`, `prepare`, …) and `pre`/`post` hooks on either can't be changed in a project: write a new script that calls them instead. Any other `package.json` change — a package, `workspaces`, `engines` — is gated by expertise.

```json
{
  "checks": [
    { "id": "unit-tests", "label": "Unit tests", "script": "test:unit", "blocking": true, "timeoutMinutes": 15 },
    { "id": "docs-sync", "label": "Docs match the live site", "script": "check:docs-sync" }
  ]
}
```

| Field            | Required | Default | Meaning                                                            |
| ---------------- | -------- | ------- | ------------------------------------------------------------------ |
| `id`             | yes      | —       | kebab-case, unique, at most 40 characters                          |
| `label`          | yes      | —       | the row's name, at most 60 characters                              |
| `script`         | yes      | —       | an npm script in `dir`'s `package.json`, run as `npm run <script>` |
| `dir`            | no       | `.`     | a folder in the project; no `..`, no absolute paths                |
| `blocking`       | no       | `false` | a failure keeps the project off Live until fixed or waived         |
| `timeoutMinutes` | no       | 10      | 1–30; past it the check is stopped and reads as an error           |
| `onRelease`      | no       | `true`  | `false` skips it when a release's own copy is checked              |

At most 10 checks. A check runs with a short fixed environment (`PATH`, `HOME`, `TMPDIR`, `LANG`, `CI=true`) — not the app's own variables — so a script that needs configuration reads it from its own `.env` files. A blocking check that was skipped or errored does not count as passed for Live.
