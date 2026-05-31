# Game Changers Movement — SPEC v0.1

> Status: initial draft. This SPEC continues an already-shipped static site (Vite + TypeScript, no UI framework) and re-targets v0.1 of the marketing page toward **investors and partners** so the site can directly help close funding.

---

## 1. Goal & why it's needed

**Goal.** Refocus the existing Game Changers Movement single-page site so that, by launch + 90 days, it has measurably contributed to **dollars raised vs. baseline** from investors, foundations, and strategic partners.

**Why this exists.**

- The current site (per `README.md`) is a faithful reproduction of a design comp aimed at a general audience ("engage, educate, and inspire young people"). That is great brand work, but it does **not** answer the questions an investor or a partnership lead asks in the first 30 seconds: *what is the ask, what is the proof, who is behind it, and what happens to my money?*
- Game Changers Movement (an Our World Too initiative) is fundraising. The team currently has no dedicated funnel for investors/partners — emails, decks, and warm intros all dead-end on a page that talks to youth and the general public.
- v0.1 closes that gap by adding an **investor & partners funnel** *on top of* the existing public-facing narrative, without re-scaffolding the site or fragmenting the brand. The seed/orchard story still leads; the funding apparatus sits underneath it.

**What v0.1 is NOT.**

- Not a donor portal, not a CRM, not a payments processor. No in-kind/stock/crypto rails. No multilingual content. (Per interview answers — explicitly out of scope.)
- Not a redesign. The design system (`tokens.css`), section composition, and "text is real selectable text" doctrine are preserved.
- Not a youth signup tool. The general audience pages remain; we add an investor track alongside them.

---

## 2. Primary audience & conversion

| | v0.1 |
| --- | --- |
| **Primary audience** | Investors and partners (foundations, family offices, mission-aligned corporates, strategic NGOs) |
| **Secondary audience** | Existing youth/general visitors (preserved, not promoted) |
| **Primary conversion** | A qualified investor/partner contact that helps progress a funding conversation (form submission **or** booked intro call **or** deck download with identity) |
| **North-star metric (90 days)** | Total dollars raised vs. pre-launch baseline, attributed via UTM + form source |
| **Leading indicators** | (a) qualified investor contacts/week, (b) deck downloads with email, (c) booked intro calls |

---

## 3. User stories (manual test charter)

Each story is a manual-test scenario; the **Outcome** column is the pass condition.

1. **Priya, foundation program officer** — lands on the site from a warm-intro email, wants to assess legitimacy in under 2 minutes.
   - *Action:* scrolls hero → mission → leadership → "For Investors & Partners" block → clicks **Request the investor brief**.
   - *Outcome:* sees a credible one-screen summary of who/what/proof and submits the investor form; her org name and role are captured and the team is notified within 5 minutes.
2. **Marcus, family-office principal** — opens the site on mobile during a flight, wants the deck.
   - *Action:* taps the sticky **Partner with us** CTA in the header → fills a 4-field form (name, email, org, intent).
   - *Outcome:* receives the investor deck (PDF) at the link on the confirmation screen and via email; the lead is tagged `source=mobile-header-cta` in the form provider.
3. **Aiyana, strategic-partnerships lead at an NGO** — arrives via a LinkedIn post.
   - *Action:* reads the **Opportunity** and **Audience** sections, jumps to the **Partner with us** anchor, books a 20-minute intro call via the embedded scheduler.
   - *Outcome:* call is on the GCM calendar with the UTM `linkedin-org-partners` attached to the booking notes.
4. **Devon, returning visitor on desktop** — was sent the URL by a board member.
   - *Action:* uses top-nav to jump to **Leadership**, then **For Investors & Partners**, then downloads the brief.
   - *Outcome:* active-nav highlighting tracks correctly across the new section; download fires a tracked event.
5. **Sam, accessibility auditor** — runs through with a keyboard and screen reader.
   - *Outcome:* every new investor-facing control is reachable by Tab, has a visible focus ring, has an accessible name; form errors are announced; color contrast passes WCAG AA against navy and paper backgrounds.

---

## 4. Architecture

<!-- architecture:begin -->

```text
(architecture not yet specified)
```

<!-- architecture:end -->

v0.1 is **additive** to the existing structure documented in the README.

### 4.1 Preserved (do not re-scaffold)

- `index.html` shell, `src/main.ts` composition root and interactions (sticky header, mobile menu, scroll-reveal, active-nav highlighting).
- `src/content.ts` as the single typed source of truth for all copy.
- `src/styles/tokens.css` and `base.css` design system; `--navy*`, `--gold`, `--teal`, `--paper`, `--ink`, `--footer`, Poppins/Inter type pairing.
- Existing sections: `nav, hero, band, problem, opportunity, mission, audience, leadership, cta, footer`.

### 4.2 New components (added in v0.1)

```
src/sections/
  investors/                # NEW — "For Investors & Partners" section
    investors.ts            # markup factory (returns HTML)
    investors.css           # section-scoped styles
  partner-form/             # NEW — investor/partner contact form
    partner-form.ts
    partner-form.css
src/content.ts              # EXTENDED — add typed `investors`, `partnerForm`, `proofPoints` blocks
src/main.ts                 # EXTENDED — compose new sections, wire form, add tracking
src/lib/                    # NEW (small)
  track.ts                  # tiny analytics event helper (no external deps yet)
  form.ts                   # form submit + validation, POSTs to provider
public/
  investor-brief.pdf        # NEW — gated investor deck (served statically)
```

### 4.3 Boundaries & key abstractions

- **Content layer** (`src/content.ts`) remains the only place copy lives. New investor copy is added here as typed fields; section modules render it.
- **Section modules** are pure functions: `(content) => string`. They never reach into the DOM directly except via `main.ts`.
- **Interactions layer** (`main.ts` + `src/lib/`) is the only place that touches `document`, attaches listeners, and emits analytics events.
- **Form provider** is abstracted behind `src/lib/form.ts`. v0.1 ships against **Formspree** (or equivalent zero-backend endpoint) configured via a build-time `VITE_FORM_ENDPOINT` env var. Swapping providers later does not touch section code.
- **Tracking** is abstracted behind `track(event, props)` in `src/lib/track.ts`. v0.1 emits to `window.dataLayer` (GTM-compatible) and to a no-op fallback if GTM is absent — no PII leaves the browser beyond what the form provider already receives.

### 4.4 Information architecture (page order)

`nav → hero → band → problem → opportunity → mission → audience → leadership → **investors (NEW)** → **partner-form (NEW)** → cta → footer`

The investor block sits *after* leadership (credibility primed) and *before* the existing general CTA, so investor-track and general-track CTAs do not compete above the fold.

---

## 5. Implementation details

### 5.1 Content model additions (`src/content.ts`)

Add the following typed shape (illustrative — names final in implementation):

```ts
export interface InvestorsContent {
  eyebrow: string;            // e.g., "For Investors & Partners"
  headline: string;           // crisp value prop for funders
  subhead: string;            // 1–2 sentences, the ask in plain language
  proofPoints: Array<{        // 3–5 credibility items
    label: string;
    detail: string;
  }>;
  useOfFunds: Array<{         // 3–5 buckets, no dollar figures required for v0.1
    bucket: string;
    purpose: string;
  }>;
  primaryCta: { label: string; href: string }; // anchors to #partner
  secondaryCta: { label: string; href: string }; // deck request / brief
}

export interface PartnerFormContent {
  heading: string;
  blurb: string;
  fields: Array<{ name: 'name'|'email'|'org'|'intent'|'notes'; label: string; required: boolean }>;
  submitLabel: string;
  successHeading: string;
  successBody: string;        // includes the brief download link
  errorBody: string;
}
```

All copy is real text in the DOM (not images) — preserves the existing doctrine.

### 5.2 Data flow — partner form

1. User fills form → client-side validation in `src/lib/form.ts` (required fields, email shape, max lengths).
2. On submit, `fetch(VITE_FORM_ENDPOINT, { method: 'POST', body: JSON })` with `Accept: application/json`.
3. On 2xx: render success state, reveal **Download the investor brief** link to `/investor-brief.pdf`, emit `track('partner_form_submit', { intent, source })`.
4. On non-2xx or network error: render inline error (live region, `role="alert"`), keep field values, emit `track('partner_form_error', { code })`.
5. UTM params present in the URL are read once on page load (`URLSearchParams`) and attached as hidden fields to the form payload.

### 5.3 State transitions (form)

`idle → validating → submitting → success | error → (error → idle on edit)`

Only one in-flight submission at a time (button disabled while `submitting`).

### 5.4 Tracked events (v0.1)

| Event | Where fired | Props |
| --- | --- | --- |
| `investor_section_view` | IntersectionObserver on investors section, fires once | `{ source }` (UTM) |
| `partner_form_submit` | Form 2xx | `{ intent, source }` |
| `partner_form_error` | Form non-2xx | `{ code, source }` |
| `brief_download` | Click on success-state download link | `{ source }` |
| `cta_click_partner` | Any "Partner with us" / "Request the brief" CTA | `{ location: 'header'|'investors'|'cta', source }` |

All events route through `track()`; absence of `window.dataLayer` is a no-op.

### 5.5 Accessibility

- New section uses semantic landmarks (`<section aria-labelledby=…>`).
- Form labels are explicit `<label for>`; errors use `aria-describedby` and `aria-live="polite"`.
- Focus order matches visual order; visible focus ring uses `--gold` on navy, `--teal` on paper.
- Color contrast verified for new combinations (gold on navy, teal on paper) — must pass WCAG AA.
- Honors `prefers-reduced-motion` for the existing scroll-reveal on the new section.

### 5.6 Performance & SEO

- No new runtime dependencies. Bundle delta target: **< 6 KB gzipped** for new TS + CSS.
- New section is server-rendered into the HTML at build time (Vite static), so no JS is required to see the investor pitch.
- Add `<meta name="description">` and `og:` tags tuned for the investor framing on the existing single page; add a JSON-LD `Organization` block including `funder`/`sameAs` if available.
- `/investor-brief.pdf` is a static asset cached by the CDN.

### 5.7 Configuration / env

- `VITE_FORM_ENDPOINT` — required at build, used by `src/lib/form.ts`.
- `VITE_GTM_ID` — optional; when set, `index.html` includes the GTM snippet; when absent, no analytics is loaded.
- No secrets committed; values come from `.env.production` (gitignored) and the CI/host's env.

### 5.8 Compliance

- Compliance constraints were **deferred** at interview time. v0.1 ships with conservative defaults so we are not painted into a corner:
  - Privacy notice link in the form footer; copy in `content.ts`.
  - No third-party trackers loaded unless `VITE_GTM_ID` is set.
  - No cookies set by our code in v0.1.
  - Form provider's data residency and retention to be documented in the launch checklist; not blocking v0.1 code.

---

## 6. Tests plan

The repo currently has **0 test files**. v0.1 introduces a minimal test footprint focused on the new investor funnel — we do not retrofit tests onto unchanged sections.

### 6.1 Tooling

- **Vitest** + **@testing-library/dom** for unit/integration of section factories and form logic. (Adds one devDependency family; no runtime deps.)
- **Playwright** (single browser, Chromium) for one end-to-end happy-path test of the partner-form flow against a mocked endpoint.
- **axe-core** invoked from a Playwright test to assert no critical a11y violations on the rendered page.

### 6.2 What is built test-first (red → green TDD)

These pieces are written **test-first** because they have clear input/output contracts and are easy to get subtly wrong:

1. `src/lib/form.ts` — validation rules and the submit state machine (`idle → submitting → success|error`). Tests written first; implementation follows.
2. `src/lib/track.ts` — event payload shape and the no-op fallback when `dataLayer` is absent. Tests written first.
3. `src/sections/investors/investors.ts` — given typed `InvestorsContent`, returns HTML containing each headline/proof-point/CTA. Snapshot-style assertions on structure (not pixel diffs); written first.
4. UTM capture: given a URL with `?utm_source=…&utm_campaign=…`, the form payload includes them. Written first.

### 6.3 What is built test-after

- CSS / layout (visual; covered by manual stories #1–#5 and Playwright a11y).
- `main.ts` composition wiring (integration smoke covers it).

### 6.4 CI tests required to pass

| Layer | Test | Command |
| --- | --- | --- |
| Type | `tsc --noEmit` (already part of `npm run build`) | `npm run build` |
| Unit | Vitest for `lib/form.ts`, `lib/track.ts`, `sections/investors/investors.ts`, `sections/partner-form/partner-form.ts` | `npm test` |
| E2E | Playwright: happy-path submit against mocked endpoint; success state shows brief link | `npm run e2e` |
| A11y | axe-core via Playwright: 0 critical violations on `/` | included in `npm run e2e` |
| Bundle | Size check: investor bundle delta ≤ 6 KB gzipped | `npm run size` (size-limit) |

CI gate: all five must be green to merge. A GitHub Actions workflow runs them on PR.

### 6.5 Manual test pass

Before launch, walk through user stories #1–#5 from §3 on desktop Chrome, mobile Safari (real device or BrowserStack), and a keyboard-only pass.

---

## 7. Team

Veteran experts to hire (sized for a ~3-week build):

- **Veteran nonprofit fundraising strategist (1)** — owns investor narrative, proof points, use-of-funds buckets, deck content. *Skill labels: major-gifts copywriting, investor-deck design, foundation grant language.*
- **Veteran TS/Vite front-end engineer (1)** — owns sections, form, tracking, build. *Skill labels: zero-dep TS, design-system CSS, Vite static builds.*
- **Veteran accessibility & QA engineer (1)** — owns axe-core integration, Playwright e2e, manual story pass, mobile QA. *Skill labels: WCAG AA, screen-reader testing, Playwright.*
- **Veteran brand/visual designer (0.5)** — owns the investor-section composition within existing tokens (no new design system). *Skill labels: editorial layout, type pairing, photo selection.*
- **Veteran nonprofit-compliance advisor (0.25, consult)** — reviews privacy copy and form-provider data handling before launch. *Skill labels: US nonprofit privacy, donor data handling.*

Total headcount: **3 full + 0.75 part-time** for ~3 weeks.

---

## 8. Implementation plan (sprints)

Three one-week sprints. Parallel tracks are noted; **→** is a blocking handoff.

### Sprint 1 — Narrative + scaffolding (week 1)

Parallel:

- **Strategist** drafts investor narrative: headline, subhead, 3–5 proof points, 3–5 use-of-funds buckets, primary/secondary CTAs. → hands typed copy to engineer for `content.ts`.
- **Engineer** scaffolds `src/sections/investors/`, `src/sections/partner-form/`, `src/lib/track.ts`, `src/lib/form.ts`; extends `content.ts` types; wires `main.ts` composition. Writes **red tests** for `form.ts`, `track.ts`, `investors.ts` (TDD).
- **Designer** sketches the investor section composition using existing tokens (no new tokens).
- **A11y/QA** sets up Vitest + Playwright + axe-core in CI; gets green pipeline on a placeholder test.

End-of-sprint demo: empty investor section renders with placeholder copy; CI is green; form validates in unit tests.

### Sprint 2 — Build out + integrate (week 2)

Parallel:

- **Engineer** turns the red tests green: real `form.ts` submit flow, real `track.ts` events, real investor section markup wired to typed content. Hooks up `VITE_FORM_ENDPOINT` (Formspree or equivalent). Adds size-limit budget.
- **Strategist** delivers final investor brief PDF (`public/investor-brief.pdf`).
- **Designer** finalizes section visuals; pairs with engineer on responsive behavior.
- **A11y/QA** writes the Playwright happy-path e2e against a mocked endpoint and the axe-core scan.
- **Compliance advisor** reviews privacy copy and confirms form-provider data handling is acceptable for v0.1.

Dependency: form endpoint provisioned by start of week 2 (strategist + engineer arrange).

End-of-sprint demo: full investor funnel works end-to-end on a staging URL.

### Sprint 3 — Polish, manual pass, launch (week 3)

- **A11y/QA** runs all five user stories on desktop + mobile + keyboard. Files bugs; engineer fixes.
- **Engineer** tunes performance, finalizes meta/OG/JSON-LD, verifies bundle budget.
- **Strategist** primes outreach: 10 warm-intro emails ready to send on launch day with UTMs already wired.
- **All** run a launch checklist (analytics live, form delivers, brief downloads, redirects clean).
- **Launch.** Tag `v0.1.0`. Start the 90-day funding-vs-baseline measurement window.

### Critical path

`Strategist narrative → engineer content types → engineer section build → QA e2e → launch`. Designer and a11y/QA tooling run in parallel and do not block the critical path.

---

## 9. Open questions (to resolve before or during Sprint 1)

- Form provider: Formspree vs. Basin vs. Tally? (Default: Formspree.)
- Scheduler for booked intro calls: Calendly vs. SavvyCal? (Default: Calendly, embedded.)
- Is there an existing baseline dollars-raised figure to compare against, and over what period? (Strategist to confirm in Sprint 1.)
- Privacy notice text — does Our World Too have an existing one we should link to instead of writing fresh?

---

## 10. Embedded Changelog

- **v0.1 (2026-05-31)** — Initial spec. Refocuses existing static site toward investors and partners; adds `investors` section, `partner-form` section, gated investor brief, lightweight tracking and form libraries; preserves existing design system and content-as-typed-source-of-truth doctrine; deliberately defers CRM/donor portal, alt-asset giving, and i18n; defines TDD scope (form/tracking/section factories) and CI gates (type, unit, e2e, a11y, bundle size).
