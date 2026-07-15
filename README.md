# Game Changers Movement

A static marketing site for the **Game Changers Movement** — *We Plant The Seed. Humanity Grows The Orchard.* — a global effort to engage, educate, and inspire young people to become Social Impact Leaders.

Built from a single design comp, faithfully reproduced as a responsive, single-page site. **TypeScript only** — no UI framework.

## Tech

- **Vite** + **TypeScript** (strict), zero runtime dependencies
- Hand-authored CSS design system (tokens → base → per-section styles)
- All copy lives in one fully-typed source of truth: [`src/content.ts`](src/content.ts) — text is real, selectable text (never images)
- Sections compose into the page in [`src/main.ts`](src/main.ts), which also wires the interactions (sticky header, mobile menu, scroll-reveal, active-nav highlighting)

## Structure

```
index.html              # shell: meta, fonts, #app mount
src/
  main.ts               # composition root + interactions
  content.ts            # all copy, typed
  styles/
    tokens.css          # colors (sampled from the design), type scale, spacing
    base.css            # reset + shared utilities
  sections/             # one <name>.ts (returns HTML) + <name>.css per section
    nav, hero, band, problem, opportunity, mission, audience, leadership, cta, footer
db/                     # intake database: migrations, tests, PostgREST config
scripts/                # build-time agent workflows + db-test.sh
```

## Develop

```bash
npm install
npm run dev        # local dev server
npm run build      # type-check + production build to dist/
npm run preview    # serve the production build
npm run db:test    # intake database tests (needs Docker, or set DATABASE_URL)
```

## Intake database

The site is static, but the intake flow — 8 questions and a phone number — is
backed by PostgreSQL behind PostgREST. Schema, migrations, tests and the API
contract live in [`db/`](db/README.md).

The phone number is sensitive: base tables are unreachable over HTTP, and the
one write endpoint (`POST /rpc/submit_intake`) is a transactional
`SECURITY DEFINER` RPC that returns an opaque submission `uuid` and nothing
else. The questionnaire ships as a **draft with no questions** — it is inert
until the 8 questions' copy is supplied and it is published.

## Design system

| Token | Value | Use |
| --- | --- | --- |
| `--navy` / `--navy-deep` / `--navy-mid` | `#233e68` / `#1b3a6b` / `#244271` | section backgrounds |
| `--ink` / `--footer` | `#0e1c2c` / `#0d0d1a` | header / footer |
| `--gold` | `#c9a84c` | primary accent (on navy) |
| `--teal` | `#1a7a6e` | secondary accent (on light sections) |
| `--paper` | `#f2f4f7` | audience section |

Display type: **Poppins**. Body type: **Inter**.

---

*An Our World Too initiative.*
