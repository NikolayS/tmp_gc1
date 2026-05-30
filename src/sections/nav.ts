import "./nav.css";
import { nav as navLinks, brand } from "../content";

export function nav(): string {
  const links = navLinks
    .map(
      (n) =>
        `<a class="nav__link" href="${n.href}">${n.label}</a>`,
    )
    .join("");

  return `<header class="site-header" id="site-header">
    <div class="container--wide nav__inner">
      <a class="nav__brand" href="#top" aria-label="${brand.nameLead} ${brand.nameAccent} ${brand.sub}">
        <span class="nav__brand-name">
          <span class="nav__brand-lead">${brand.nameLead}</span> <span class="nav__brand-accent">${brand.nameAccent}</span>
        </span>
        <span class="nav__brand-sub">${brand.sub}</span>
      </a>

      <nav class="nav__menu" aria-label="Primary">
        ${links}
      </nav>

      <button class="nav__toggle" type="button" aria-label="Toggle menu" aria-expanded="false">
        <span></span>
        <span></span>
        <span></span>
      </button>
    </div>
  </header>`;
}
