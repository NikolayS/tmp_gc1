import "./problem.css";
import { problem as content } from "../content";

export function problem(): string {
  // Derive the numeric portion and the trailing symbol from the stat string
  // (e.g. "86%" -> "86" + "%") so the styling follows the content, not a hard-code.
  const statMatch = content.stat.match(/^([\d.,]+)(.*)$/);
  const statNum = statMatch ? statMatch[1] : content.stat;
  const statSym = statMatch ? statMatch[2] : "";

  // Emphasise the two key words in the FIRST right-column paragraph only.
  const firstRight = content.rightBody[0]
    .replace(/\bintent\b/, "<em>intent</em>")
    .replace(/\bimpact\b/, "<em>impact</em>");

  const rightParas = content.rightBody
    .map((para, i) => `<p class="problem__p">${i === 0 ? firstRight : para}</p>`)
    .join("");

  return `<section class="problem section" id="problem">
    <div class="container">
      <header class="problem__head reveal">
        <p class="eyebrow problem__eyebrow">${content.eyebrow}</p>
        <h2 class="problem__title">
          <span>${content.title[0]}</span>
          <span>${content.title[1]}</span>
        </h2>
      </header>

      <div class="problem__grid">
        <div class="problem__left reveal" data-delay="1">
          <p class="problem__stat" aria-label="${content.stat}">
            <span class="problem__stat-num">${statNum}</span><span class="problem__stat-pct">${statSym}</span>
          </p>
          <p class="problem__stat-caption">${content.statCaption}</p>
          <span class="problem__rule" aria-hidden="true"></span>
          <p class="problem__left-body">${content.leftBody}</p>
        </div>

        <div class="problem__right reveal" data-delay="2">
          ${rightParas}
          <aside class="problem__callout">
            <h3 class="problem__callout-title">${content.callout.title}</h3>
            <p class="problem__callout-body">${content.callout.body}</p>
          </aside>
        </div>
      </div>
    </div>
  </section>`;
}
