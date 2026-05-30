/**
 * content.ts — Single source of truth for ALL copy on the page.
 *
 * Every word here is transcribed from the source design. Section render
 * functions MUST pull their text from this module (never hard-code copy),
 * so the site stays "texts must be texts" — real, selectable, editable text.
 */

export interface NavLink {
  label: string;
  href: string;
}

export interface Force {
  index: string;
  title: string;
  body: string;
}

export interface MiniChannel {
  code: string;
  title: string;
  body: string;
}

export interface AudiencePoint {
  index: string;
  title: string;
  body: string;
}

export interface TeamMember {
  initials: string;
  name: string;
  role: string;
  bio: string;
  link?: { label: string; href: string };
  featured?: boolean;
}

export const nav: NavLink[] = [
  { label: "Problem", href: "#problem" },
  { label: "Opportunity", href: "#opportunity" },
  { label: "Mission", href: "#mission" },
  { label: "Audience", href: "#audience" },
  { label: "Leadership", href: "#leadership" },
  { label: "Contact", href: "#contact" },
];

export const brand = {
  nameLead: "GAME",
  nameAccent: "CHANGERS",
  sub: "MOVEMENT",
  tagline: "We Plant The Seed. Humanity Grows The Orchard.",
  initiative: "An Our World Too Initiative",
};

export const hero = {
  eyebrow: "We Plant The Seed — Humanity Grows The Orchard",
  titleLead: "GAME CHANGERS",
  titleAccent: "MOVEMENT",
  lead: "A global effort to engage, educate, and inspire young people to become Social Impact Leaders.",
  quote: "Most people inherit the future. Game Changers create it.",
  quoteAttribution: "Dave McGuigan, Founder",
  scroll: "Scroll",
};

export const band = {
  words: ["Educate", "Motivate", "Train", "Connect"],
  sub: "Building a Generation of Social Impact Leaders",
};

export const problem = {
  eyebrow: "The Problem",
  title: ["There Is a Gap Between", "Caring and Results."],
  stat: "86%",
  statCaption:
    "of people globally say they want to make a positive difference in the world.",
  leftBody:
    "Almost none of that caring ever becomes sustained, organized action — not because people don’t care enough, but because they don’t know where to start, who to trust, or whether their effort will matter.",
  rightBody: [
    "The Humanity Gap is the distance between intent and impact — between caring deeply about the world and actually doing something that changes it.",
    "It is not a shortage of good people. It is a shortage of the education, motivation, training, and connection those good people need to become effective leaders.",
    "Game Changers is being created to bridge that gap.",
  ],
  callout: {
    title: "The Humanity Gap",
    body: "The distance between intent and impact. Between caring and results. Between the world you want to live in and the one you are actually building. Game Changers bridges it — one young leader at a time.",
  },
};

export const opportunity = {
  eyebrow: "The Opportunity",
  title: ["Three Forces.", "One Moment."],
  lead: "No generation before this one has possessed all three simultaneously. The window is open — and Game Changers is built to use it.",
  forces: [
    {
      index: "1",
      title: "Global Awareness",
      body: "Billions of people now understand the world’s greatest challenges simultaneously — for the first time in history. The knowledge exists. The will exists. The moment is here.",
    },
    {
      index: "2",
      title: "Global Connectivity",
      body: "People can find, organize, and coordinate across every border and time zone instantly. The tools for collective action are finally in everyone’s pocket, every moment of every day.",
    },
    {
      index: "3",
      title: "Artificial Intelligence",
      body: "AI can now personalize guidance and mentoring at a scale never before possible — supporting every young leader, wherever they are, whenever they need it.",
    },
  ] as Force[],
  quote:
    "Previous generations had the will. This generation has the will and the tools. Game Changers is the effort built to bring them together.",
  quoteEmphasis: "and",
};

export const mission = {
  eyebrow: "Our Mission",
  title: ["Going Where", "Young People Are."],
  lead: "We go where high school and college students gather — delivering one powerful message.",
  channels: [
    {
      code: "SCH",
      title: "Schools",
      body: "Assemblies, classrooms, and campus organizations — reaching students where they already gather and learn every day.",
    },
    {
      code: "WEB",
      title: "Online",
      body: "Social platforms and digital communities where young people already live, connect, and share what matters to them.",
    },
    {
      code: "FTH",
      title: "Worship",
      body: "Faith communities where values are already central and a spirit of service is already part of the culture.",
    },
    {
      code: "SPT",
      title: "Sports",
      body: "Athletic clubs and teams built on shared purpose and the understanding that together, you go further.",
    },
  ] as MiniChannel[],
  message: {
    label: "The Message We Deliver",
    body: "That changing the world isn’t someday, done by someone else — it’s now, and it’s you that will change the world for the better, forever. And through that realization, you will begin the greatest adventure of a lifetime. Game Changers supports that journey with an online App providing career-building training, connectivity with like-minded individuals and organizations, and 24/7 mentoring for those who want to go deeper.",
  },
};

export const audience = {
  eyebrow: "Our Audience",
  title: ["High School &", "College Students."],
  lead: "This is the moment when identity, values, habits, and leadership take root — before competing priorities crowd them out. We are not building one-time volunteers. We are building the next generation of purpose-driven Social Impact Leaders.",
  points: [
    {
      index: "01",
      title: "Identity Is Still Forming",
      body: "These are the years when young people discover who they are and what they stand for — before the world tells them to settle. The caring gene is most activatable before cynicism takes hold.",
    },
    {
      index: "02",
      title: "Values & Habits Take Root for Life",
      body: "The ethical frameworks and action patterns established now tend to become lifelong defaults. We meet them at the moment of maximum influence.",
    },
    {
      index: "03",
      title: "They Are Digital Natives",
      body: "This generation lives, connects, and organizes online naturally — uniquely positioned to leverage the tools of global connectivity and AI-assisted coordination.",
    },
    {
      index: "04",
      title: "They Know the World Needs Attention",
      body: "Young people today are acutely aware of the challenges ahead. They want to act. They simply need the education, motivation, training, and connection to do it.",
    },
  ] as AudiencePoint[],
  story: {
    title: "Meet Maya — Age 17",
    paragraphs: [
      "Maya sees a 30-second Game Changers clip on Instagram. She takes the 5-Minute Challenge and discovers she’s a Community Builder. She writes a short statement about food insecurity in her city.",
      "Her App coach reaches out 48 hours later. She shares the Challenge with two friends. Together, they take their first action.",
      "Six months later, Maya has organized two food drives through a local organization and recruited three more people. Her record of impact lands her an internship with a regional food bank.",
      "She was never lectured. She was never guilted. She simply discovered who she was — and found the support to act on it.",
    ],
    footnote: "The Journey Begins With One Message",
  },
};

export const leadership = {
  eyebrow: "Leadership",
  title: ["The People", "Building This."],
  lead: "An interdisciplinary team united by one conviction: this generation can change the world — and they deserve the tools to do it.",
  members: [
    {
      initials: "DM",
      name: "Dave McGuigan",
      role: "Founder & Creator · Chair & CEO, Our World Too, PBC",
      bio: "Dave is the founder and principal architect of Game Changers. Over 40 years of experience at the intersection of entrepreneurship, strategic development, communications, healthcare innovation, and systems thinking — consistently building practical frameworks that align individuals and organizations around collaborative solutions. He believes that humanity’s greatest untapped resource is organized human potential.",
      featured: true,
    },
    {
      initials: "SW",
      name: "Scott Westerman",
      role: "North American Marketing & Collegiate Outreach",
      bio: "Extensive experience in communications, alumni engagement, higher education outreach, and media strategy. Scott guides Game Changers’ complete outreach and helps communicate complex ideas in accessible, human-centered ways.",
    },
    {
      initials: "CR",
      name: "Cynthia Rice",
      role: "Non-Profit Organization Involvement",
      bio: "Significant experience in nonprofit leadership, educational engagement, and strategic community collaboration. Cynthia strengthens Game Changers’ partnerships with educational institutions, nonprofit organizations, and philanthropic leaders.",
    },
    {
      initials: "NT",
      name: "Niell Talbot",
      role: "Motivational Leadership & Human Performance",
      bio: "Based in the United Kingdom, Niell brings motivational leadership expertise and purpose-centered engagement philosophy. His work helps individuals recognize and activate untapped potential — a cornerstone of the Game Changers mission.",
    },
    {
      initials: "NS",
      name: "Nikolay Samokhvalov",
      role: "Website & App Development",
      bio: "Founder of PostgresAI. Advanced expertise in software engineering, AI systems, and scalable digital infrastructure. Nikolay leads all website and App development, building the platform that will connect a generation of Social Impact Leaders.",
      link: {
        label: "linkedin.com/in/samokhvalov",
        href: "https://linkedin.com/in/samokhvalov",
      },
    },
    {
      initials: "CC",
      name: "Chris Capen",
      role: "Publications & High School Outreach",
      bio: "Extensive experience in educational publishing, youth engagement, and curriculum-oriented communications — translating large-scale concepts into accessible, motivational frameworks for students and educators.",
    },
    {
      initials: "SM",
      name: "Stacey Murphy",
      role: "Content Development & Academic Development",
      bio: "Consciousness-centered leadership development, organizational transformation expertise, and human potential facilitation. Stacey ensures the Game Changers curriculum begins with self-awareness, empathy, and personal responsibility.",
    },
    {
      initials: "CS",
      name: "Chris Shuler",
      role: "Strategic Partner Relations",
      bio: "Relationship-building expertise and mission-driven organizational development experience. Chris cultivates strategic alliances with organizations, institutions, and community leaders that advance the Game Changers mission.",
    },
    {
      initials: "JD",
      name: "John deTar",
      role: "Data & Management · South American Development",
      bio: "Expertise in data systems, information management, and measurable impact frameworks — ensuring Game Changers stays accountable and strategically adaptive. Also leads South American development efforts.",
    },
    {
      initials: "SG",
      name: "Simon Guo",
      role: "Strategic Partner · Asia/Pacific Development",
      bio: "Decades of international business leadership and cross-cultural communications expertise. Simon supports the initiative’s Asia/Pacific development and global relationship architecture.",
    },
    {
      initials: "CN",
      name: "Catherine Nabukalu",
      role: "Programmatic Measurement · Africa Development",
      bio: "International sustainability expertise, environmental systems knowledge, and programmatic measurement capabilities. Catherine leads impact evaluation methodologies and Africa development initiatives.",
    },
  ] as TeamMember[],
  org: {
    initials: "OWT",
    name: "Our World Too, PBC",
    role: "Parent Organization & Operating Foundation · 100 Leaders in 20+ Countries",
    body: "Our World Too is a Public Benefit Corporation dedicated to enrolling humanity in the fight for sustainability and social impact. Represented by 100 seasoned community leaders in 20+ countries, OWT champions community development and social impact initiatives where economic sustainability and self-reliance are prioritized — providing the organizational backbone that makes Game Changers possible.",
    link: { label: "www.ourworldtoo.com", href: "https://www.ourworldtoo.com" },
  },
  built: {
    label: "What Is Already Built",
    items: [
      "Game Changers Handbook — U.S. Copyright Filed",
      "21 Ascensions Curriculum",
      "Identity Activation Plans",
      "Operations Manual",
      "Strategic Partners Identified",
      "Marketing & Technology Leadership Secured",
      "100 Leaders in 20+ Countries — Our World Too",
    ],
  },
};

export const cta = {
  eyebrow: "Get In Touch",
  titleLines: ["Changing the World", "Isn’t Someday."],
  titleAccent: "It’s Now.",
  body: "The seeds we plant will grow long after we’ve left the room — and the leaders they produce will change the world. Join us.",
  email: "dmcguigan@ourworldtoo.com",
  site: "gamechangersmovement.com",
};

export const footer = {
  nameLead: "GAME",
  nameAccent: "CHANGERS",
  tagline: "We Plant The Seed. Humanity Grows The Orchard. · An Our World Too Initiative",
  copyright: "© 2026 Our World Too, PBC · All Rights Reserved",
  links: nav,
};
