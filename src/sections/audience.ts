import "./audience.css";
import { audience as content } from "../content";

export function audience(): string {
  // The design shows every point fully expanded (a static list, not a
  // single-open accordion), so render all items open and without a toggle glyph.
  const items = content.points
    .map((p) => {
      return `
        <div class="audience__item is-open">
          <div class="audience__head">
            <span class="audience__num">${p.index}</span>
            <span class="audience__title">${p.title}</span>
          </div>
          <div class="audience__body">
            <p class="audience__bodytext">${p.body}</p>
          </div>
        </div>`;
    })
    .join("");

  const storyParas = content.story.paragraphs
    .map((para) => `<p class="audience__storypara">${para}</p>`)
    .join("");

  return `<section class="audience section" id="audience">
    <div class="container">
      <div class="audience__intro reveal">
        <p class="eyebrow audience__eyebrow">${content.eyebrow}</p>
        <h2 class="audience__title-h2">
          <span>${content.title[0]}</span>
          <span>${content.title[1]}</span>
        </h2>
        <p class="lead audience__lead">${content.lead}</p>
      </div>

      <div class="audience__grid">
        <div class="audience__list reveal" data-delay="1">
          ${items}
        </div>

        <aside class="audience__story reveal" data-delay="2">
          <h3 class="audience__story-title">${content.story.title}</h3>
          ${storyParas}
          <p class="audience__footnote">${content.story.footnote}</p>
        </aside>
      </div>
    </div>
  </section>`;
}
