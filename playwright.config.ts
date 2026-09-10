import { defineConfig } from '@playwright/test'
import fs from 'fs'
import path from 'path'

/**
 * The port `web` actually serves on, from the env file the platform writes when it gives this
 * project its ports. Every project gets its own, so the old blanket `localhost:5173` was a
 * guess that came true only for whichever checkout started first — the rest of the time the
 * journeys drove somebody else's app.
 */
function webPort(): number {
  const envFile = path.resolve(__dirname, 'web/.env.development.local')
  const raw = fs.existsSync(envFile) ? fs.readFileSync(envFile, 'utf8') : ''
  return Number(raw.match(/^\s*WEB_PORT\s*=\s*(\d+)\s*$/m)?.[1]) || 5173
}

/**
 * e2e harness (RFC 0039 §4, §7). Journeys live in `e2e/<feature>/*.spec.ts`; the
 * controlled visual check in `e2e/visual/pages.spec.ts` with committed baselines under
 * `e2e/__screenshots__/` (§7.1 — re-baselining is always an explicit action).
 *
 * `retries: 2` is the decided flake policy (§10): a pass-on-retry reports as a pass and
 * the retry count is recorded by the platform's test-run job.
 */
export default defineConfig({
  testDir: 'e2e',
  retries: 2,
  reporter: process.env.PLAYWRIGHT_JSON_OUTPUT_NAME ? [['json'], ['line']] : [['line']],
  snapshotPathTemplate: 'e2e/__screenshots__/{testFilePath}/{arg}{ext}',
  use: {
    baseURL: process.env.E2E_BASE_URL ?? `http://localhost:${webPort()}`,
    screenshot: 'only-on-failure',
  },
  expect: {
    toHaveScreenshot: {
      // Page-level shots at a fixed viewport; small anti-aliasing drift is not a regression.
      maxDiffPixelRatio: 0.02,
    },
  },
})
