import "./opportunity.css";
import { opportunity as content } from "../content";

export function opportunity(): string {
  const cards = content.forces
    .map(
      (f, i) => `
      <article class="forces__card reveal" data-delay="${i + 1}">
        <span class="forces__index" aria-hidden="true">${f.index}</span>
        <h3 class="forces__card-title">${f.title}</h3>
        <p class="forces__card-body">${f.body}</p>
      </article>`
    )
    .join("");

  const quote = content.quote.replace(
    ` ${content.quoteEmphasis} `,
    ` <span class="forces__em">${content.quoteEmphasis}</span> `
  );

  return `<section class="forces section" id="opportunity">
    <div class="container">
      <p class="eyebrow forces__eyebrow reveal">${content.eyebrow}</p>
      <h2 class="forces__title reveal" data-delay="1">
        <span>${content.title[0]}</span>
        <span>${content.title[1]}</span>
      </h2>
      <p class="lead forces__lead reveal" data-delay="2">${content.lead}</p>

      <div class="forces__grid">${cards}</div>

      <blockquote class="forces__quote reveal">${quote}</blockquote>
    </div>
  </section>`;
}
