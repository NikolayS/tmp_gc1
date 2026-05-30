/**
 * main.ts — Composition root.
 *
 * Imports every section (each returns its markup as an HTML string), assembles
 * the page into #app, then wires all client-side interactions in TypeScript:
 *   - sticky header scrolled-state + mobile menu toggle
 *   - audience accordion (expand / collapse)
 *   - scroll-reveal animations (IntersectionObserver)
 *   - active nav-link highlighting tied to the section in view
 */

import "./styles/tokens.css";
import "./styles/base.css";

import { nav } from "./sections/nav";
import { hero } from "./sections/hero";
import { band } from "./sections/band";
import { problem } from "./sections/problem";
import { opportunity } from "./sections/opportunity";
import { mission } from "./sections/mission";
import { audience } from "./sections/audience";
import { leadership } from "./sections/leadership";
import { cta } from "./sections/cta";
import { footer } from "./sections/footer";

// ---------------------------------------------------------------------------
// Render
// ---------------------------------------------------------------------------
const app = document.querySelector<HTMLDivElement>("#app");

if (!app) {
  throw new Error("#app mount point not found");
}

app.innerHTML = [
  nav(),
  hero(),
  band(),
  problem(),
  opportunity(),
  mission(),
  audience(),
  leadership(),
  cta(),
  footer(),
].join("\n");

// ---------------------------------------------------------------------------
// Interactions
// ---------------------------------------------------------------------------
const prefersReducedMotion = window.matchMedia(
  "(prefers-reduced-motion: reduce)"
).matches;

/** Sticky header: add .is-scrolled once the user leaves the very top. */
function initHeader(): void {
  const header = document.querySelector<HTMLElement>("#site-header");
  if (!header) return;

  const onScroll = (): void => {
    header.classList.toggle("is-scrolled", window.scrollY > 24);
  };
  onScroll();
  window.addEventListener("scroll", onScroll, { passive: true });

  // Mobile menu toggle
  const toggle = header.querySelector<HTMLButtonElement>(".nav__toggle");
  const menu = header.querySelector<HTMLElement>(".nav__menu");

  const setOpen = (open: boolean): void => {
    header.classList.toggle("is-open", open);
    toggle?.setAttribute("aria-expanded", String(open));
  };

  toggle?.addEventListener("click", () => {
    setOpen(!header.classList.contains("is-open"));
  });

  // Close the mobile menu after navigating to an anchor.
  menu?.querySelectorAll<HTMLAnchorElement>("a").forEach((link) => {
    link.addEventListener("click", () => setOpen(false));
  });

  // Close on Escape.
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape") setOpen(false);
  });
}

/** Scroll-reveal: fade/slide elements in as they enter the viewport. */
function initReveal(): void {
  const revealables = document.querySelectorAll<HTMLElement>(".reveal");

  if (prefersReducedMotion || !("IntersectionObserver" in window)) {
    revealables.forEach((el) => el.classList.add("is-visible"));
    return;
  }

  const observer = new IntersectionObserver(
    (entries, obs) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add("is-visible");
          obs.unobserve(entry.target);
        }
      });
    },
    { threshold: 0.12, rootMargin: "0px 0px -8% 0px" }
  );

  revealables.forEach((el) => observer.observe(el));
}

/** Active nav link: highlight the link whose section is currently in view. */
function initActiveNav(): void {
  const links = Array.from(
    document.querySelectorAll<HTMLAnchorElement>('.nav__menu a[href^="#"]')
  );
  if (links.length === 0 || !("IntersectionObserver" in window)) return;

  const byId = new Map<string, HTMLAnchorElement>();
  links.forEach((link) => {
    const id = link.getAttribute("href")?.slice(1);
    if (id) byId.set(id, link);
  });

  const sections = Array.from(byId.keys())
    .map((id) => document.getElementById(id))
    .filter((el): el is HTMLElement => el !== null);

  const setActive = (id: string): void => {
    links.forEach((l) =>
      l.classList.toggle("is-active", l.getAttribute("href") === `#${id}`)
    );
  };

  const observer = new IntersectionObserver(
    (entries) => {
      const visible = entries
        .filter((e) => e.isIntersecting)
        .sort((a, b) => b.intersectionRatio - a.intersectionRatio)[0];
      if (visible?.target.id) setActive(visible.target.id);
    },
    { rootMargin: "-45% 0px -50% 0px", threshold: [0, 0.25, 0.5] }
  );

  sections.forEach((section) => observer.observe(section));
}

initHeader();
initReveal();
initActiveNav();
