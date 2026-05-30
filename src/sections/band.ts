import "./band.css";
import { band as bandContent } from "../content";

export function band(): string {
  const words = bandContent.words
    .map(
      (word, i) =>
        `${i > 0 ? '<span class="band__dot" aria-hidden="true">·</span>' : ""}<span class="band__word">${word}</span>`,
    )
    .join("");

  return `<section class="band">
    <div class="band__inner reveal">
      <p class="band__words">${words}</p>
      <p class="band__sub">${bandContent.sub}</p>
    </div>
  </section>`;
}
