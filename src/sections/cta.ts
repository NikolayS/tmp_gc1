import "./cta.css";
import { cta as content } from "../content";

export function cta(): string {
  return `<section class="cta section" id="contact">
    <div class="container cta__inner">
      <p class="eyebrow cta__eyebrow reveal">${content.eyebrow}</p>

      <h2 class="cta__title reveal" data-delay="1">
        <span class="cta__line">${content.titleLines[0]}</span>
        <span class="cta__line">${content.titleLines[1]}</span>
        <span class="cta__line cta__accent">${content.titleAccent}</span>
      </h2>

      <p class="lead cta__body reveal" data-delay="2">${content.body}</p>

      <div class="cta__contact reveal" data-delay="3">
        <a class="cta__email link-gold" href="mailto:${content.email}">${content.email}</a>
        <p class="cta__site">${content.site}</p>
      </div>
    </div>
  </section>`;
}
