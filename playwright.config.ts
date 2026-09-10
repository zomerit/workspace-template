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

/** The api's own port, from the same place the api reads it. Never a literal: see `webPort`. */
function apiPort(): number {
  const envFile = path.resolve(__dirname, 'api/.env')
  const raw = fs.existsSync(envFile) ? fs.readFileSync(envFile, 'utf8') : ''
  return Number(raw.match(/^\s*PORT\s*=\s*(\d+)\s*$/m)?.[1]) || 3400
}

const baseUrl = process.env.E2E_BASE_URL ?? `http://localhost:${webPort()}`

/** A project spends its whole Design stage with no api at all, so there may be nothing to start. */
const hasApi = fs.existsSync(path.resolve(__dirname, 'api/package.json'))

/**
 * Whether this run is responsible for the app it tests.
 *
 * Local journeys are, and used to assume somebody had a dev server up: with nothing on the
 * port every spec failed at `page.goto` with `ERR_CONNECTION_REFUSED`, which reads as the
 * features being broken rather than absent. A base url pointing somewhere else — a deployed
 * preview — is already served, and booting a local copy behind it would prove nothing.
 */
const servesItself = ['localhost', '127.0.0.1'].includes(new URL(baseUrl).hostname)

/**
 * The servers the journeys need, started on the ports the checkout's own env files name.
 *
 * `reuseExistingServer` is what makes this cheap in practice: a developer with `npm run dev`
 * already running keeps that process, and only an empty port causes a boot.
 */
const webServer = servesItself
  ? [
      ...(hasApi
        ? [
            {
              command: 'npm -w api run dev',
              port: apiPort(),
              reuseExistingServer: !process.env.CI,
              timeout: 120_000,
            },
          ]
        : []),
      {
        command: 'npm -w web run dev',
        url: baseUrl,
        reuseExistingServer: !process.env.CI,
        timeout: 120_000,
      },
    ]
  : undefined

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
  webServer,
  use: {
    baseURL: baseUrl,
    screenshot: 'only-on-failure',
  },
  expect: {
    toHaveScreenshot: {
      // Page-level shots at a fixed viewport; small anti-aliasing drift is not a regression.
      maxDiffPixelRatio: 0.02,
    },
  },
})
