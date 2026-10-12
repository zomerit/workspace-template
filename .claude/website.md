---
paths:
  - 'www*/**'
---

# Website conventions (shared / boilerplate)

> Normative rules for a project's **website** — the public pages in `www/` (or `www-<name>/`).
> RFC 0110 is the design record behind them. A website is **not** a web app: there is no sign-in,
> no kit, no nav menu and no theme tokens here. For `web/` and `web-<name>/` see `web.md`.

## What a website is

An **Astro** site, built to plain static HTML: one file per page, no JavaScript unless a page has a
reason for it, so it loads fast and search engines and AI assistants can read it. It is an npm
workspace member of the project, published on its own address beside the apps (`www.<project>…`).
Content is Markdown or MDX in the repo — no CMS, no server rendering, no Astro adapters.

## The contract — what publish and preview rely on

Keep these true. Publishing the website checks them first, and a website that breaks one cannot be
published reliably. Starting from the project's own starter, they already hold.

1. The folder is listed in the root `package.json` `workspaces`.
2. An `astro.config.*` sits at the folder root (that is how the platform recognises a website).
3. `output: 'static'`, and `npm run build` writes the site to **`dist/`** with an `index.html`.
4. **Directory-style routes:** `trailingSlash: 'never'` and `build.format: 'directory'`. The
   published site serves `/about` as `/about/index.html`; a site built as `about.html` would 404.
5. **`site` comes from the `SITE_URL` environment variable** at build time, never a literal address.
   Canonical URLs and the sitemap must point at whichever address is being published or previewed.
6. **No `/api` calls.** The website's distribution has no api behind it. If a page needs the
   backend (a contact form), stop and ask — do not add a fetch to an address you guessed.
7. A **`test` script** (`astro check`) so the commit gate has something to run, and a `build` script.

Do not change the five lines of `astro.config.mjs` that carry the contract (`output`,
`trailingSlash`, `build.format`, `site`, and the sitemap integration) while doing something else.

## Pages and layout

- **Every page renders through `src/layouts/Base.astro`.** It owns the `<head>`: title,
  description, canonical URL, Open Graph and Twitter tags, favicon, `lang`. Pass `title`,
  `description` and `image` as props; never hand-write meta tags in a page.
- **Site-wide facts live in `src/site.json`** (name, default title and description, social image,
  locale). The Website page in Sapilon edits that file, so keep it JSON and keep those five keys.
  The business's own facts (address, phone, opening hours, prices) belong in one data module under
  `src/data/`, imported wherever they appear — never retyped in several pages.
- **One `h1` per page**, and headings in order (`h2` under `h1`, never skipping a level).
- **Real text before decoration.** A page says what the business does in the first screen, in words
  a reader (and a crawler) can read — not in an image, not behind a script.
- Every page has its own `<title>` and meta description, written for that page. Never reuse the
  home page's.
- Internal links are root-relative (`/about`), with no trailing slash.
- Add a page by adding a file under `src/pages/`. A section whose pages share a shape (services,
  articles) is a **content collection** (`src/content.config.ts`) with a dynamic route, not a
  folder of near-copies.
- `404.astro` must exist: the published site answers a missing page with `/404.html`.

## Styling

Tailwind CSS v4, configured in CSS only (`src/styles/global.css`, no `tailwind.config.js`). The
brand ramp (`--color-brand-50…950`) in its `@theme` block was generated once from the project's
brand color and is the site's own now — edit it freely. The website does not share the web app's
theme tokens on purpose; they are different products with different typography.

## Images, scripts, fonts

- Images go through `astro:assets` (`<Image />`) with meaningful `alt` text and explicit
  dimensions, so they are resized, converted and never shift the layout. A purely decorative image
  has `alt=""`.
- **No client JavaScript without a reason.** A page that needs interactivity may use an Astro
  island (`client:visible` or `client:idle`, never `client:load` by default). Adding a UI framework
  (`@astrojs/react`) is a decision, not a convenience: say why in the commit.
- No third-party scripts (analytics, chat widgets, tag managers) unless the user asked for one by
  name. A cookie banner is the user's decision, not a default.
- Self-host fonts (`@fontsource/*`) rather than loading them from a font CDN.

## SEO and structured data

- The sitemap (`@astrojs/sitemap`) and `public/robots.txt` are in place from the start. Keep
  `robots.txt` allowing everything unless the user asks otherwise, and keep the sitemap integration.
- Add JSON-LD (`<script type="application/ld+json">`) for what the business is — `Organization` or
  `LocalBusiness` on the home page, `Article` on articles — generated from the data module, so it
  can never disagree with the page.
- Never write claims the business didn't give you (awards, years in business, certifications,
  reviews). If a page needs a fact you don't have, leave a clearly marked gap and ask.

## Publishing

The owner publishes the website from Website › Publish; a website change needs no app publish.
Never run a deploy or publish command yourself, and never tell the owner to publish the apps for a
website change. When a turn changes the website, the owner is offered **Publish website** at the end
of your answer.

## Preview, build and verification

- The preview is the real build: `astro build` with `SITE_URL` set to the preview address. A page
  the build rejects fails the preview, and would have failed publishing.
- To check your work, run the website's build command (`build-www`, or `build-<folder>`) and then
  `npm test -w <folder>`. A green `astro check` plus a green build is the bar.
- `npm run dev -w <folder>` serves the site on the port in the folder's `.env.development.local`
  (`SITE_PORT`) — useful by hand, not needed in the agent's turns.

## Not here

- No sign-in, no session, no Cognito, no dev-sign-in. A page that should be private is a page in a
  web app.
- No `_internal/`, no kit components, no `Nav Menu`, `Icons`, `Web Manifest`, `Layout` or `Theme`
  pages — those belong to web apps.
- Don't add pages that call the project's api, or edit `api/` for the website's sake.
- A website has no platform updates. If the platform needs a change in an existing website, it
  arrives as a migration guide for you to apply, not a merge.
