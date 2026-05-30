import "./hero.css";
import { hero as content } from "../content";

export function hero(): string {
  return `<section class="hero" id="top">
  <div class="container hero__inner">
    <p class="eyebrow hero__eyebrow reveal" data-delay="1">
      <span class="hero__eyebrow-rule" aria-hidden="true"></span>${content.eyebrow}
    </p>

    <h1 class="hero__title reveal" data-delay="2">
      <span class="hero__title-lead">${content.titleLead}</span>
      <span class="hero__title-accent">${content.titleAccent}</span>
    </h1>

    <p class="lead hero__lead reveal" data-delay="3">${content.lead}</p>

    <blockquote class="hero__quote reveal" data-delay="4">
      <p class="hero__quote-text">${content.quote}</p>
      <cite class="hero__quote-cite">&mdash; ${content.quoteAttribution}</cite>
    </blockquote>
  </div>

  <div class="hero__scroll" aria-hidden="true">
    <span class="hero__scroll-label">${content.scroll}</span>
    <span class="hero__scroll-line"></span>
  </div>
</section>`;
}
