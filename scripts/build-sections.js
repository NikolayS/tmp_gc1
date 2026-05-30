export const meta = {
  name: 'gc-build-sections',
  description: 'Fan out 10 section builders for the Game Changers static site against a locked design system',
  phases: [{ title: 'Build', detail: 'one agent per page section, in parallel' }],
};

// ----------------------------------------------------------------------------
// Shared brief — every section author receives this verbatim. It pins the
// architecture, the render contract, the available design tokens / utilities,
// the content-module shape, and the fidelity rules so 10 independently-authored
// sections drop into one coherent page.
// ----------------------------------------------------------------------------
const BRIEF = `
You are building ONE section of a single-page static marketing site for "Game Changers Movement".
The project is Vite + TypeScript. The design system is ALREADY LOCKED — do not invent colors, fonts, or spacing.

## Your deliverable (exactly two files)
1. src/sections/<KEY>.ts
2. src/sections/<KEY>.css

The .ts file MUST look like:
\`\`\`ts
import "./<KEY>.css";
import { <named imports> } from "../content";
export function <KEY>(): string {
  return \`<section ...> ... </section>\`;
}
\`\`\`
- Export a single function named exactly <KEY> that RETURNS an HTML string (no DOM APIs, no innerHTML here — just return the markup string).
- TypeScript strict mode is on (noUnusedLocals/Params). Import only what you use. No \`any\`.
- ALL human-readable copy MUST come from the content module (import it) — NEVER hard-code sentences. Interpolate, e.g. \`\${problem.statCaption}\`. (Texts must be real, selectable text — never images of text.)
- You may map over arrays from content with .map(...).join("").
- Escaping: the content already contains the correct typography (curly quotes, em dashes). Just interpolate it.

## Available CSS custom properties (from src/styles/tokens.css) — USE THESE, do not hard-code hex:
Colors: --ink #0e1c2c, --footer #0d0d1a, --navy #233e68, --navy-deep #1b3a6b, --navy-mid #244271,
  --navy-quote #16325c, --card #2a4369, --card-soft #2e486f, --gold #c9a84c, --gold-soft #d8b85a,
  --gold-deep #b8973c, --teal #1a7a6e, --paper #f2f4f7, --white #ffffff.
Text: --t-on-navy, --t-on-navy-muted, --t-on-navy-faint, --t-heading (#1b3a6b), --t-body, --t-muted, --t-faint.
Lines: --line-light, --line-on-navy.
Fonts: --font-display ("Poppins"), --font-body ("Inter").
Type scale: --fs-hero, --fs-h1, --fs-h2, --fs-h3, --fs-stat, --fs-lead, --fs-body, --fs-sm, --fs-eyebrow.
Line-heights: --lh-tight, --lh-snug, --lh-body. Letter-spacing: --ls-eyebrow (.22em), --ls-display.
Layout: --container (1200px), --container-wide (1320px), --gutter (clamp), --section-y (clamp), --radius, --radius-lg, --header-h (76px).
Motion: --ease, --dur.

## Shared utility classes already defined in base.css (reuse, don't redefine):
- .container / .container--wide  (centered max-width wrapper with --gutter padding)
- .section  (vertical section padding = --section-y)
- .eyebrow  (uppercase letter-spaced kicker; default color gold. For LIGHT sections set color:var(--teal) via your own class.)
- .lead  (italic lead paragraph at --fs-lead)
- .btn / .btn--gold / .btn--ghost
- .link-gold  (gold inline link with underline-on-hover)
- .reveal  (start hidden; main.ts adds .is-visible to fade/slide in. Add data-delay="1".."5" to stagger.)

## CSS rules
- Put ALL your styles in src/sections/<KEY>.css.
- Prefix EVERY class you create with "<PREFIX>" to avoid collisions with other sections. (e.g. .<PREFIX>__title)
- Use the design tokens (var(--x)) for every color, font, and major spacing value.
- Mobile-first responsive: the layout must look right from 360px to 1440px+. Use clamp()/grid/flex.
  Add breakpoints (e.g. @media (max-width: 860px)) so multi-column layouts stack on mobile.
- Use the .reveal class on major blocks so they animate in on scroll (main.ts handles the observer).
- Do NOT import fonts (already loaded in index.html). Do NOT touch any other file.

## Fidelity
- Look at the provided design crop image(s) with the Read tool. Match layout, proportions, alignment,
  type weight/scale, and spacing as closely as possible. The hex palette is already captured in the tokens above.
- This is a premium, editorial, mission-driven brand: generous whitespace, confident large display type,
  restrained gold accents, crisp hairline borders. Make it look polished and production-grade.

When done, return the structured result describing what you built.
`;

const CONTENT_PATH = '/Users/nik/github/tmp_gc1/src/content.ts';
const C = '/tmp/gc_sections';

const RESULT_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  properties: {
    key: { type: 'string' },
    tsFile: { type: 'string' },
    cssFile: { type: 'string' },
    classPrefix: { type: 'string' },
    summary: { type: 'string', description: 'one-paragraph description of what was built' },
    fidelityNotes: { type: 'string', description: 'any place you deviated from the crop and why' },
  },
  required: ['key', 'tsFile', 'cssFile', 'summary'],
};

// Per-section specs.
const SECTIONS = [
  {
    key: 'nav',
    prefix: 'nav',
    imports: 'nav, brand',
    crops: [`${C}/hero.png`],
    spec: `
SECTION: Site header / top navigation (renders BEFORE the hero; it is fixed over the dark hero).
Markup root: <header class="site-header" id="site-header"> ... </header> (NOT a .section).
Layout: a .container--wide flex row, space-between, vertically centered, height var(--header-h).
LEFT — brand lockup (link href="#top"):
  - Line 1: <span class="nav__brand-lead">\${brand.nameLead}</span> <span class="nav__brand-accent">\${brand.nameAccent}</span>
    GAME = white, CHANGERS = gold; font-display, weight 700, ~1.05rem, letter-spacing .06em, uppercase.
  - Line 2: \${brand.sub} ("MOVEMENT") tiny (~.55rem), gold, letter-spacing ~.5em, uppercase, slightly indented under the name.
RIGHT — primary nav: <nav class="nav__menu"> with a link per item in the \`nav\` array
  (\${n.label} -> \${n.href}). Uppercase, font-body 600, ~.78rem, letter-spacing .14em,
  color rgba(255,255,255,.8), gold on hover, gap ~2rem.
MOBILE: include <button class="nav__toggle" aria-label="Toggle menu" aria-expanded="false"> with 3 <span> bars.
  Hide the toggle on desktop; below 860px hide .nav__menu by default and show it as a full-width dropdown panel
  (position the menu below the header) when the header has class .is-open. Style BOTH states; main.ts toggles .is-open
  and aria-expanded. Also style a .is-scrolled state on .site-header (main.ts adds it after scrolling): solid var(--ink)
  background + subtle bottom shadow. Default (top of page) state: translucent dark — background: rgba(14,28,44,.72) with
  backdrop-filter: blur(8px). position: fixed; top:0; left:0; right:0; z-index:100.
`,
  },
  {
    key: 'hero',
    prefix: 'hero',
    imports: 'hero',
    crops: [`${C}/hero.png`],
    spec: `
SECTION: Hero. Root: <section class="hero" id="top">. Background var(--navy). min-height: 100vh.
Add a FAINT grid texture overlay (a pseudo-element with repeating linear-gradients, ~1px lines, rgba(255,255,255,.05),
cell ~84px) to echo the blueprint feel in the crop. Content sits in a .container, left-aligned, vertically centered
(use flex column, justify-content:center; add top padding so it clears the fixed header).
ORDER:
  1. Eyebrow: a small gold uppercase letter-spaced line with a leading short gold dash/rule, text \${hero.eyebrow}
     ("We Plant The Seed — Humanity Grows The Orchard"). Render dash via a ::before or a <span> rule.
  2. <h1> with two parts:
       <span class="hero__title-lead">\${hero.titleLead}</span>  -> "GAME CHANGERS", white, font-display weight 800,
         var(--fs-hero), line-height --lh-tight, letter-spacing -.01em, uppercase.
       <span class="hero__title-accent">\${hero.titleAccent}</span> -> "MOVEMENT", gold, weight 400-500, much wider
         letter-spacing (~.34em), uppercase, sized ~ 0.4x of the GAME CHANGERS line (clamp ~1.6rem..3.2rem), on its own line.
  3. Lead: italic, \${hero.lead}, color var(--t-on-navy-muted), font-display italic, var(--fs-lead), max-width ~46ch.
  4. Quote block (left gold rule): italic "\${hero.quote}" then attribution "— \${hero.quoteAttribution}" in small gold/muted.
  5. Scroll indicator pinned near the bottom-center: small uppercase letter-spaced \${hero.scroll} ("Scroll") with a thin
     vertical animated line beneath it. Use position relative within hero / absolute for the indicator.
Use .reveal with staggered data-delay on items 1-4.
`,
  },
  {
    key: 'band',
    prefix: 'band',
    imports: 'band',
    crops: [`${C}/band.png`],
    spec: `
SECTION: Gold marquee band. Root: <section class="band"> (full-bleed). Background var(--gold). Relatively SHORT
(padding-block ~3rem). Centered content.
  - Line 1: the words \${band.words.join(...)} ("Educate · Motivate · Train · Connect") joined with a middot " · " separator.
    UPPERCASE, navy (var(--navy-deep)), font-display weight 600, large (clamp ~1.4rem..2.2rem), letter-spacing ~.04em.
    Render each word in a <span> and the middot in a span with reduced opacity for nice rhythm.
  - Line 2: \${band.sub} ("Building a Generation of Social Impact Leaders") UPPERCASE, navy, font-body 600,
    small (~.85rem), letter-spacing ~.18em, slightly transparent navy.
`,
  },
  {
    key: 'problem',
    prefix: 'problem',
    imports: 'problem',
    crops: [`${C}/problem.png`],
    spec: `
SECTION: The Problem. Root: <section class="problem section" id="problem">. Background var(--white). Text dark.
TOP: eyebrow TEAL (class .problem__eyebrow { color: var(--teal) } + reuse .eyebrow) text \${problem.eyebrow} ("The Problem").
  Then <h2 class="problem__title"> with the two lines \${problem.title[0]} and \${problem.title[1]}
  ("There Is a Gap Between" / "Caring and Results."), navy (var(--t-heading)), var(--fs-h2), weight 600, line-height ~1.08.
BODY: a two-column grid (grid-template-columns: 1fr 1fr; gap ~clamp(2rem,5vw,5rem)); stacks to 1 col under 860px.
  LEFT column:
    - The stat \${problem.stat} ("86%") VERY large (var(--fs-stat)). Style the digits "86" in GOLD and the "%" in navy.
      (Render as <span class="problem__stat-num">86</span><span class="problem__stat-pct">%</span> — split the string is fine,
      but prefer deriving from \${problem.stat}.)
    - Caption italic navy \${problem.statCaption}.
    - A short TEAL horizontal divider rule (~64px wide, 3px, var(--teal)).
    - \${problem.leftBody} in muted body color (var(--t-muted)).
  RIGHT column:
    - \${problem.rightBody[0]}, \${problem.rightBody[1]}, \${problem.rightBody[2]} as paragraphs (body color). In the FIRST
      paragraph the words "intent" and "impact" should be italic emphasis (wrap them in <em>) — do this with a small
      .replace on the string for those two words only; keep it robust.
    - Then a callout box .problem__callout: background var(--navy-deep), gold LEFT border (4px var(--gold)), padding ~2rem,
      title \${problem.callout.title} ("The Humanity Gap") in GOLD, font-display, ~1.25rem; body \${problem.callout.body}
      in light text (rgba white .85). Slight radius.
`,
  },
  {
    key: 'opportunity',
    prefix: 'forces',
    imports: 'opportunity',
    crops: [`${C}/opportunity.png`],
    spec: `
SECTION: The Opportunity / Three Forces. Root: <section class="forces section" id="opportunity">.
Background: var(--navy-deep) (optionally a subtle vertical gradient to var(--navy-mid)). Text light.
TOP: gold eyebrow \${opportunity.eyebrow} ("The Opportunity"); <h2> two white lines \${opportunity.title[0]}/\${opportunity.title[1]}
  ("Three Forces." / "One Moment."), var(--fs-h2), weight 700; then lead italic muted \${opportunity.lead}.
CARDS: a 3-column grid (stacks under 860px) from \${opportunity.forces}. Each .forces__card:
  - subtle border 1px var(--line-on-navy), padding ~2rem, on a slightly lifted bg (rgba(255,255,255,.03)).
  - a GOLD top rule (a 2px var(--gold) line spanning the card top — via border-top or a ::before).
  - the big faint index \${f.index} (1/2/3) positioned top-right, large (~3rem), color rgba(255,255,255,.10), font-display.
  - title \${f.title} white, font-display ~1.5rem.
  - body \${f.body} in var(--t-on-navy-muted), ~.95rem.
QUOTE BAND below the cards: .forces__quote — full width within container, bg rgba(255,255,255,.04), gold LEFT border 3px,
  padding ~2rem 2.5rem, italic white text var(--fs-lead) holding \${opportunity.quote}. Emphasize the word
  \${opportunity.quoteEmphasis} ("and") in gold via a .replace wrapping that standalone word in <span class="forces__em">.
Use .reveal with stagger on the cards.
`,
  },
  {
    key: 'mission',
    prefix: 'mission',
    imports: 'mission',
    crops: [`${C}/mission.png`],
    spec: `
SECTION: Our Mission / Going Where Young People Are. Root: <section class="mission section" id="mission">.
Background var(--navy) (or navy-mid). Text light.
TOP: gold eyebrow \${mission.eyebrow} ("Our Mission"); <h2> two white lines \${mission.title[0]}/\${mission.title[1]}
  ("Going Where" / "Young People Are."); lead italic muted \${mission.lead}.
CHANNELS: a 4-column grid (2 cols under 860px, 1 col under 520px) from \${mission.channels}. Each .mission__channel:
  - big code \${ch.code} (SCH/WEB/FTH/SPT) in GOLD, font-display, ~2rem, weight 600.
  - title \${ch.title} white, font-display ~1.1rem, with a little space above.
  - body \${ch.body} in var(--t-on-navy-muted), ~.9rem.
  - separate the columns with thin vertical hairlines (border-left var(--line-on-navy)) on >=860px, OR a gold top rule per item
    to match the crop — look at the crop and match. Add some left padding when using vertical rules.
MESSAGE PANEL below: .mission__message — wide panel, bg rgba(255,255,255,.04), subtle border var(--line-on-navy),
  gold LEFT border accent, padding ~2rem 2.5rem. Gold label \${mission.message.label} ("The Message We Deliver")
  (uppercase, letter-spaced, ~.8rem). Then \${mission.message.body} in light muted text, slightly larger (~1.05rem) line-height 1.7.
Use .reveal with stagger.
`,
  },
  {
    key: 'audience',
    prefix: 'audience',
    imports: 'audience',
    crops: [`${C}/audience.png`],
    spec: `
SECTION: Our Audience / High School & College Students. Root: <section class="audience section" id="audience">.
Background var(--paper) (off-white). Text dark/navy.
TOP: TEAL eyebrow \${audience.eyebrow} ("Our Audience"); <h2> two navy lines \${audience.title[0]}/\${audience.title[1]}
  ("High School &" / "College Students."); lead italic in muted navy \${audience.lead}.
BODY: a two-column grid: LEFT (~1fr) the accordion list, RIGHT (~0.85fr) the Maya story sidebar. Stacks under 900px.
LEFT — accordion from \${audience.points}. Each item .audience__item is a white card with a hairline border / soft shadow,
  rounded var(--radius). Header is a <button class="audience__head" aria-expanded="false"> containing:
    - a circular number badge .audience__num (pale cream bg e.g. rgba(201,168,76,.16), the number \${p.index} ("01") in
      navy, font-display 600);
    - the title \${p.title} navy, font-display ~1.05rem;
    - a small +/chevron indicator on the right that rotates when open.
  Body .audience__body holds \${p.body} (muted). It is collapsible: collapsed by default via max-height:0/overflow:hidden,
  expanded when the item has class .is-open (main.ts toggles .is-open + aria-expanded). Give the FIRST item .is-open and
  aria-expanded="true" in the markup so the page opens with one expanded.
RIGHT — .audience__story: a navy box (background var(--navy-quote)), padding ~2.25rem, rounded, with a gold left accent.
  At top a large gold quotation-mark glyph (e.g. a <span>“</span> styled big & gold, or use the char ❝).
  Title \${audience.story.title} ("Meet Maya — Age 17") in GOLD, font-display ~1.3rem.
  Then the 4 paragraphs \${audience.story.paragraphs} in light text (rgba white .82), ~.95rem.
  Footnote \${audience.story.footnote} ("The Journey Begins With One Message") in GOLD uppercase letter-spaced ~.75rem at the bottom.
`,
  },
  {
    key: 'leadership',
    prefix: 'team',
    imports: 'leadership',
    crops: [`${C}/leadership_featured.png`, `${C}/leadership_grid.png`, `${C}/leadership_org_built.png`],
    spec: `
SECTION: Leadership / The People Building This. Root: <section class="team section" id="leadership">.
Background var(--navy-mid). Text light. This is a LONG section — build it carefully in this order:
TOP: gold eyebrow \${leadership.eyebrow} ("Leadership"); <h2> two white lines \${leadership.title[0]}/\${leadership.title[1]}
  ("The People" / "Building This."); lead italic muted \${leadership.lead}.
Helper: write a small internal function that renders a member card from a TeamMember. Card .team__card:
  - subtle bg rgba(255,255,255,.03), 1px var(--line-on-navy) border, GOLD top rule (2px), padding ~1.75rem, radius.
  - avatar .team__avatar: a filled GOLD circle (var(--gold)) with the \${m.initials} centered in navy (var(--navy-deep)),
    font-display 600. ~52px (bigger ~72px for featured/org).
  - name \${m.name} white font-display ~1.15rem (~1.6rem featured/org).
  - role \${m.role} in GOLD, uppercase, font-body 600, ~.7rem, letter-spacing .12em.
  - bio \${m.bio} in var(--t-on-navy-muted), ~.92rem.
  - if m.link: render <a class="link-gold" href="\${m.link.href}">\${m.link.label} →</a>.
LAYOUT:
  1. FEATURED card = the member with featured:true (Dave McGuigan). Render it FULL-WIDTH, larger avatar, bio across the width.
  2. GRID = all NON-featured members in a 3-column grid (2 cols <=900px, 1 col <=560px), gap ~1.5rem.
  3. ORG card = \${leadership.org}: full-width card styled like the featured card; avatar "OWT"; name "Our World Too, PBC";
     role = \${leadership.org.role}; body \${leadership.org.body}; link \${leadership.org.link}.
  4. BUILT box .team__built: wide panel (bg rgba(255,255,255,.03), border, padding ~2rem). Gold label
     \${leadership.built.label} ("What Is Already Built") uppercase letter-spaced. Then \${leadership.built.items} as a wrap of
     PILL tags: each a rounded-full chip with 1px gold border, gold text, transparent bg, padding ~.5rem 1rem, small.
Use .reveal with stagger across cards.
`,
  },
  {
    key: 'cta',
    prefix: 'cta',
    imports: 'cta',
    crops: [`${C}/cta.png`],
    spec: `
SECTION: Final CTA / Get In Touch. Root: <section class="cta section" id="contact">. Background var(--navy).
CENTERED content, container max-width ~900px, text-align center.
  - gold eyebrow \${cta.eyebrow} ("Get In Touch"), centered.
  - <h2 class="cta__title"> VERY large display: render \${cta.titleLines[0]} and \${cta.titleLines[1]} on their own lines in WHITE,
    then \${cta.titleAccent} ("It's Now.") on its own line in GOLD. font-display weight 800, var(--fs-h1) scaled up
    (this is the biggest type besides the hero — use clamp up to ~6rem), line-height ~1.0.
  - lead italic muted \${cta.body}, centered, max-width ~620px, margin inline auto.
  - email: a big gold link <a class="cta__email link-gold" href="mailto:\${cta.email}">\${cta.email}</a>, ~1.4rem, underlined.
  - site: \${cta.site} ("gamechangersmovement.com") in faint muted text below, small.
Use .reveal with stagger.
`,
  },
  {
    key: 'footer',
    prefix: 'footer',
    imports: 'footer',
    crops: [`${C}/footer.png`],
    spec: `
SECTION: Footer. Root: <footer class="site-footer">. Background var(--footer) (#0d0d1a). Text muted light.
A .container--wide flex row, space-between, wraps on mobile (stack, gap).
LEFT:
  - brand lockup: <span class="footer__lead">\${footer.nameLead}</span> <span class="footer__accent">\${footer.nameAccent}</span>
    (GAME white, CHANGERS gold), font-display 700, ~1.1rem, uppercase, letter-spacing .05em.
  - tagline \${footer.tagline} in faint text (~.8rem, var(--t-on-navy-faint)).
  - copyright \${footer.copyright} fainter, ~.75rem, margin-top.
RIGHT:
  - <nav class="footer__nav"> with the \${footer.links} array (\${l.label} -> \${l.href}); horizontal wrap, ~.85rem,
    color rgba(255,255,255,.6), gold on hover, gap ~1.5rem.
Top hairline border (1px rgba(255,255,255,.08)) above the footer content.
`,
  },
];

phase('Build');
log(`Building ${SECTIONS.length} sections in parallel against the locked design system…`);

const results = await parallel(
  SECTIONS.map((s) => () => {
    const cropLines = s.crops.map((c) => `  - ${c}`).join('\n');
    const prompt = `${BRIEF}

================= YOUR SECTION =================
KEY (function + file name): ${s.key}
CSS CLASS PREFIX: ${s.prefix}
IMPORT FROM ../content: ${s.imports}

DESIGN CROP IMAGE(S) — open each with the Read tool and match it:
${cropLines}

Also Read ${CONTENT_PATH} to confirm the EXACT field names and shapes of what you import (it is fully typed).

SECTION SPEC:
${s.spec}

Now create:
  - /Users/nik/github/tmp_gc1/src/sections/${s.key}.ts
  - /Users/nik/github/tmp_gc1/src/sections/${s.key}.css
Then return the structured result. Do not edit any other file.`;
    return agent(prompt, {
      label: `build:${s.key}`,
      phase: 'Build',
      schema: RESULT_SCHEMA,
    }).then((r) => r && { ...r, key: s.key });
  })
);

return results.filter(Boolean);
