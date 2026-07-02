## General conventions

- **Folder names are always kebab-case** across the entire repo — `web/`, `api/`, `agent/`, feature folders, lib folders, everything. No exceptions regardless of language or layer.

## Testing (RFC 0039)

Tests are **keyed to features by path convention** — the file's location decides which
feature and layer it belongs to; there are no metadata files:

```
api/src/features/<f>/tests/<case>.test.ts   → feature <f>, api layer   (npm run test:api, in api/)
<app>/src/features/<f>/lib/<fn>.test.ts     → feature <f>, unit layer  (npm test, in the app)
e2e/<f>/<journey>.spec.ts                   → feature <f>, e2e layer   (npm run test:e2e, at the root)
```

- **e2e journeys** (Playwright): one spec per main user journey of a feature, against the
  running apps (`E2E_BASE_URL`), authenticated as the seeded test user. `retries: 2` is
  the flake policy — write specs that don't need it.
- **Visual checks** live in `e2e/visual/pages.spec.ts`: one `toHaveScreenshot` per
  declared page in a stable seeded state, baselines committed under
  `e2e/__screenshots__/`. **Never update a baseline as a side effect** — re-baselining is
  an explicit, user-approved action.
- **When a turn edits a feature that has tests, leave that feature's unit + api tests
  green before finishing** (e2e is run from the Tests panel or the deploy gate, not per
  turn).
