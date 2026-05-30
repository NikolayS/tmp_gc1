import "./leadership.css";
import { leadership as content } from "../content";
import type { TeamMember } from "../content";

function teamCard(m: TeamMember, variant: "featured" | "grid", delay = 0): string {
  const wide = variant === "featured";
  const link = m.link
    ? `<a class="link-gold team__link" href="${m.link.href}">${m.link.label} →</a>`
    : "";
  return `
    <article class="team__card${wide ? " team__card--wide" : ""} reveal"${
      delay ? ` data-delay="${delay}"` : ""
    }>
      <span class="team__avatar${wide ? " team__avatar--lg" : ""}" aria-hidden="true">${m.initials}</span>
      <div class="team__card-body">
        <h3 class="team__name${wide ? " team__name--lg" : ""}">${m.name}</h3>
        <p class="team__role">${m.role}</p>
        <p class="team__bio">${m.bio}</p>
        ${link}
      </div>
    </article>`;
}

export function leadership(): string {
  const featured = content.members.find((m) => m.featured);
  const rest = content.members.filter((m) => !m.featured);

  const featuredCard = featured ? teamCard(featured, "featured") : "";

  const grid = rest
    .map((m, i) => teamCard(m, "grid", (i % 5) + 1))
    .join("");

  const org = content.org;
  const orgCard = `
    <article class="team__card team__card--wide reveal">
      <span class="team__avatar team__avatar--lg" aria-hidden="true">${org.initials}</span>
      <div class="team__card-body">
        <h3 class="team__name team__name--lg">${org.name}</h3>
        <p class="team__role">${org.role}</p>
        <p class="team__bio">${org.body}</p>
        <a class="link-gold team__link" href="${org.link.href}">${org.link.label} →</a>
      </div>
    </article>`;

  const pills = content.built.items
    .map((item) => `<li class="team__pill">${item}</li>`)
    .join("");

  return `<section class="team section" id="leadership">
    <div class="container">
      <header class="team__head reveal">
        <p class="eyebrow team__eyebrow">${content.eyebrow}</p>
        <h2 class="team__title">
          <span>${content.title[0]}</span>
          <span>${content.title[1]}</span>
        </h2>
        <p class="lead team__lead">${content.lead}</p>
      </header>

      ${featuredCard}

      <div class="team__grid">${grid}</div>

      ${orgCard}

      <div class="team__built reveal">
        <p class="team__built-label">${content.built.label}</p>
        <ul class="team__pills">${pills}</ul>
      </div>
    </div>
  </section>`;
}
