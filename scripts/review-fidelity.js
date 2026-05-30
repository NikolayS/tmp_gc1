export const meta = {
  name: 'gc-review-fidelity',
  description: 'Adversarially compare each rendered section screenshot against the original design crop',
  phases: [{ title: 'Review', detail: 'one reviewer per section: rendered vs design' }],
};

// args = [{ key, renderedPath, designPath }, ...]
let parsedArgs = args;
if (typeof parsedArgs === 'string') {
  try { parsedArgs = JSON.parse(parsedArgs); } catch { parsedArgs = []; }
}
const pairs = Array.isArray(parsedArgs) ? parsedArgs : [];

const FINDING_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  properties: {
    key: { type: 'string' },
    matchScore: {
      type: 'number',
      description: '0-100 how faithfully the rendered output matches the design crop',
    },
    findings: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        properties: {
          area: { type: 'string', description: 'which element/region' },
          issue: { type: 'string', description: 'what differs from the design' },
          severity: { type: 'string', enum: ['high', 'medium', 'low'] },
          fix: { type: 'string', description: 'concrete CSS/markup change to apply (mention the file/class)' },
        },
        required: ['area', 'issue', 'severity', 'fix'],
      },
    },
  },
  required: ['key', 'matchScore', 'findings'],
};

phase('Review');
log(`Reviewing ${pairs.length} sections: rendered screenshot vs design crop…`);

const results = await parallel(
  pairs.map((p) => () => {
    const prompt = `You are a meticulous design-QA reviewer with a sharp eye for visual fidelity.

Compare a RENDERED screenshot of a built web section against the ORIGINAL design it must reproduce.

Open BOTH images with the Read tool:
  - RENDERED (our build):   ${p.renderedPath}
  - DESIGN (ground truth):  ${p.designPath}

Section key: ${p.key}

Report ONLY meaningful differences a designer would care about, in priority order:
  - layout & alignment (columns, order, position, wrapping)
  - type: relative size, weight, case, letter-spacing, line-length
  - color usage (navy vs gold vs teal vs white; right accent in the right place)
  - spacing / proportion / whitespace balance
  - MISSING or EXTRA elements, and any wrong/garbled text
Ignore: exact pixel-perfect font rasterization, the browser scrollbar, and tiny sub-pixel nudges.

For each difference give a CONCRETE fix naming the file (src/sections/${p.key}.ts or src/sections/${p.key}.css)
and the class to change. Be specific (e.g. "increase --fs / font-size", "swap color to var(--gold)",
"this should be 3 columns not 2", "the gold top rule is missing").

Give an honest matchScore (0-100). If it already matches well, return few or no findings — do not invent problems.
Return the structured result.`;
    return agent(prompt, {
      label: `review:${p.key}`,
      phase: 'Review',
      schema: FINDING_SCHEMA,
    });
  })
);

return results.filter(Boolean);
