import { defineConfig } from '@playwright/test'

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
    baseURL: process.env.E2E_BASE_URL ?? 'http://localhost:5173',
    screenshot: 'only-on-failure',
  },
  expect: {
    toHaveScreenshot: {
      // Page-level shots at a fixed viewport; small anti-aliasing drift is not a regression.
      maxDiffPixelRatio: 0.02,
    },
  },
})
