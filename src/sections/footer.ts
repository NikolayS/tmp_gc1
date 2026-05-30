import "./footer.css";
import { footer as footerContent } from "../content";

export function footer(): string {
  return `<footer class="site-footer">
    <div class="container--wide footer__inner reveal">
      <div class="footer__left">
        <p class="footer__brand">
          <span class="footer__lead">${footerContent.nameLead}</span> <span class="footer__accent">${footerContent.nameAccent}</span>
        </p>
        <p class="footer__tagline">${footerContent.tagline}</p>
        <p class="footer__copyright">${footerContent.copyright}</p>
      </div>
      <nav class="footer__nav" aria-label="Footer">
        ${footerContent.links
          .map(
            (l) =>
              `<a class="footer__link" href="${l.href}">${l.label}</a>`,
          )
          .join("")}
      </nav>
    </div>
  </footer>`;
}
