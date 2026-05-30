import "./mission.css";
import { mission as content } from "../content";

export function mission(): string {
  const channels = content.channels
    .map(
      (ch, i) => `
        <article class="mission__channel reveal" data-delay="${(i % 5) + 1}">
          <span class="mission__code">${ch.code}</span>
          <h3 class="mission__channel-title">${ch.title}</h3>
          <p class="mission__channel-body">${ch.body}</p>
        </article>`,
    )
    .join("");

  return `<section class="mission section" id="mission">
    <div class="container">
      <header class="mission__head reveal">
        <p class="eyebrow mission__eyebrow">${content.eyebrow}</p>
        <h2 class="mission__title">
          <span>${content.title[0]}</span>
          <span>${content.title[1]}</span>
        </h2>
        <p class="lead mission__lead">${content.lead}</p>
      </header>

      <div class="mission__channels reveal" data-delay="1">
        ${channels}
      </div>

      <div class="mission__message reveal" data-delay="2">
        <p class="mission__message-label">${content.message.label}</p>
        <p class="mission__message-body">${content.message.body}</p>
      </div>
    </div>
  </section>`;
}
