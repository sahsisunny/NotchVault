export const APP_VERSION = "1.1.0";
export const RELEASE_DATE = "2026-12-26";
export const CREATOR_NAME = "Sunny Sahsi";
export const CREATOR_URL = "https://sunnysahsi.com";
export const CONTACT_EMAIL = "sahsisunny@gmail.com";
export const GITHUB_URL = "https://github.com/sahsisunny";
export const LINKEDIN_URL = "https://www.linkedin.com/in/sahsisunny/";
export const TWITTER_URL = "https://www.twitter.com/sahsisunny";
export const REPO_URL = "https://github.com/sahsisunny/NotchVault";
export const WALKTHROUGH_YOUTUBE_ID = "yXwc18AH-yo";
export const WALKTHROUGH_YOUTUBE_URL = `https://www.youtube.com/watch?v=${WALKTHROUGH_YOUTUBE_ID}`;

export function getWalkthroughEmbedUrl(options?: {
  start?: number;
  autoplay?: boolean;
}): string {
  const params = new URLSearchParams({
    rel: "0",
    modestbranding: "1",
    playsinline: "1",
  });
  if (options?.autoplay) params.set("autoplay", "1");
  if (typeof options?.start === "number" && options.start > 0) {
    params.set("start", String(Math.floor(options.start)));
  }
  return `https://www.youtube-nocookie.com/embed/${WALKTHROUGH_YOUTUBE_ID}?${params.toString()}`;
}

export interface NotchPreset {
  id: string;
  title: string;
  width: number;
  height: number;
}

export const NOTCH_PRESETS: NotchPreset[] = [
  { id: "mini", title: "Mini", width: 400, height: 240 },
  { id: "compact", title: "Compact", width: 436, height: 280 },
  { id: "standard", title: "Standard", width: 468, height: 316 },
  { id: "large", title: "Large", width: 540, height: 380 },
  { id: "wide", title: "Wide", width: 620, height: 440 },
];

export type CopyFxId = "aurora" | "contour" | "shockwave" | "minimal";

export interface CopyFxStyle {
  id: CopyFxId;
  name: string;
  tag: string;
}

export const COPY_FX_STYLES: CopyFxStyle[] = [
  { id: "aurora", name: "Aurora Ingest", tag: "Comet streams + liquid orbs" },
  { id: "contour", name: "Contour Pulse", tag: "Angular rim + sonar rings" },
  { id: "shockwave", name: "Shockwave Ripple", tag: "Concentric light waves" },
  { id: "minimal", name: "Minimal Slide", tag: "Calm hairline shimmer" },
];

export type OpenAnimId = "fluid" | "elastic" | "origami" | "curtain" | "snappy";

export interface OpenAnimStyle {
  id: OpenAnimId;
  name: string;
  tag: string;
}

export const OPEN_ANIM_STYLES: OpenAnimStyle[] = [
  { id: "fluid", name: "Fluid Spring", tag: "Dynamic Island morph" },
  { id: "elastic", name: "Elastic Bounce", tag: "Rubbery overshoot pop" },
  { id: "origami", name: "Origami Unfold", tag: "3D bezel hinge" },
  { id: "curtain", name: "Curtain Reveal", tag: "Two-stage drop" },
  { id: "snappy", name: "Snappy Crisp", tag: "Taut utility glide" },
];

export type QuickActionId = "copy" | "pin" | "smartTitle" | "polish" | "delete" | "vault" | "open";

export interface NotchQuickActionDef {
  id: QuickActionId;
  label: string;
  defaultOn: boolean;
}

export const NOTCH_QUICK_ACTIONS: NotchQuickActionDef[] = [
  { id: "copy", label: "Copy", defaultOn: true },
  { id: "pin", label: "Pin", defaultOn: true },
  { id: "smartTitle", label: "Fix Title", defaultOn: false },
  { id: "polish", label: "Polish", defaultOn: false },
  { id: "vault", label: "Vault", defaultOn: false },
  { id: "open", label: "Open", defaultOn: false },
  { id: "delete", label: "Delete", defaultOn: false },
];

export interface ContentKindBadge {
  short: string;
  name: string;
  color: string;
  group: "Code" | "Data" | "Web" | "Media" | "System";
}

export const CONTENT_KINDS: ContentKindBadge[] = [
  { short: "TEXT", name: "Plain Text", color: "#64748B", group: "System" },
  { short: "CODE", name: "Code", color: "#BF5AF2", group: "Code" },
  { short: "JSON", name: "JSON", color: "#30D158", group: "Data" },
  { short: "XML", name: "XML", color: "#FF9F0A", group: "Data" },
  { short: "HTML", name: "HTML", color: "#FF9F0A", group: "Code" },
  { short: "CSS", name: "CSS", color: "#5AC8FA", group: "Code" },
  { short: "SQL", name: "SQL", color: "#0A84FF", group: "Data" },
  { short: "URL", name: "URL", color: "#5AC8FA", group: "Web" },
  { short: "EMAIL", name: "Email", color: "#0A84FF", group: "Web" },
  { short: "PHONE", name: "Phone", color: "#30D158", group: "Web" },
  { short: "UUID", name: "UUID", color: "#5E5CE6", group: "Data" },
  { short: "JWT", name: "JWT", color: "#FF9F0A", group: "Data" },
  { short: "B64", name: "Base64", color: "#BF5AF2", group: "Data" },
  { short: "TIME", name: "Timestamp", color: "#64D2FF", group: "Data" },
  { short: "COLOR", name: "Color", color: "#FF375F", group: "Media" },
  { short: "SHELL", name: "Shell", color: "#FF9F0A", group: "Code" },
  { short: "MD", name: "Markdown", color: "#30D158", group: "Code" },
  { short: "IMG", name: "Image", color: "#FF375F", group: "Media" },
  { short: "FILE", name: "File", color: "#0A84FF", group: "System" },
];

export interface VaultBrandDef {
  name: string;
  bg: string;
  fg: string;
  mark: string;
  tokens: string[];
}

export const VAULT_BRANDS: VaultBrandDef[] = [
  { name: "Anthropic", bg: "#D97757", fg: "#FFFFFF", mark: "A\\", tokens: ["anthropic", "claude", "sk-ant"] },
  { name: "OpenAI", bg: "#10A37F", fg: "#FFFFFF", mark: "✦", tokens: ["openai", "chatgpt", "gpt", "sk-proj", "sk-"] },
  { name: "Google", bg: "#2563EB", fg: "#FFFFFF", mark: "G", tokens: ["gemini", "google", "gcp", "aiza"] },
  { name: "Stripe", bg: "#635BFF", fg: "#FFFFFF", mark: "S", tokens: ["stripe", "sk_live", "rk_live", "whsec"] },
  { name: "GitHub", bg: "#24292F", fg: "#FFFFFF", mark: "</>", tokens: ["github", "ghp_", "gho_", "github_pat"] },
  { name: "AWS", bg: "#FF9900", fg: "#111827", mark: "AWS", tokens: ["aws", "amazon", "bedrock", "s3", "akia"] },
  { name: "Vercel", bg: "#0F172A", fg: "#FFFFFF", mark: "▲", tokens: ["vercel"] },
  { name: "Cloudflare", bg: "#F38020", fg: "#FFFFFF", mark: "CF", tokens: ["cloudflare", "workers", "r2"] },
  { name: "Supabase", bg: "#3ECF8E", fg: "#0F172A", mark: "⚡", tokens: ["supabase"] },
  { name: "Neon", bg: "#00E599", fg: "#0F172A", mark: "N", tokens: ["neon"] },
  { name: "MongoDB", bg: "#00ED64", fg: "#001E2B", mark: "M", tokens: ["mongo", "atlas"] },
  { name: "Redis", bg: "#DC382D", fg: "#FFFFFF", mark: "R", tokens: ["redis", "upstash"] },
  { name: "Postgres", bg: "#336791", fg: "#FFFFFF", mark: "DB", tokens: ["postgres", "mysql", "database", "sql", "rds"] },
  { name: "Docker", bg: "#2496ED", fg: "#FFFFFF", mark: "Dk", tokens: ["docker"] },
  { name: "Netlify", bg: "#00C7B7", fg: "#0F172A", mark: "N", tokens: ["netlify"] },
  { name: "Azure", bg: "#0078D4", fg: "#FFFFFF", mark: "Az", tokens: ["azure", "microsoft", "entra"] },
  { name: "Firebase", bg: "#F59E0B", fg: "#FFFFFF", mark: "Fb", tokens: ["firebase"] },
  { name: "Hugging Face", bg: "#FACC15", fg: "#1F2937", mark: "HF", tokens: ["hugging", "hf_"] },
  { name: "Groq", bg: "#F55036", fg: "#FFFFFF", mark: "Gq", tokens: ["groq"] },
  { name: "Mistral", bg: "#FA520F", fg: "#FFFFFF", mark: "M", tokens: ["mistral"] },
  { name: "Slack", bg: "#4A154B", fg: "#FFFFFF", mark: "#", tokens: ["slack", "xoxb", "xoxp"] },
  { name: "Discord", bg: "#5865F2", fg: "#FFFFFF", mark: "Dc", tokens: ["discord"] },
  { name: "Twilio", bg: "#F22F46", fg: "#FFFFFF", mark: "Tw", tokens: ["twilio"] },
  { name: "Linear", bg: "#5E6AD2", fg: "#FFFFFF", mark: "L", tokens: ["linear"] },
  { name: "Figma", bg: "#A259FF", fg: "#FFFFFF", mark: "F", tokens: ["figma"] },
  { name: "Auth0", bg: "#EB5424", fg: "#FFFFFF", mark: "A0", tokens: ["auth0"] },
  { name: "Clerk", bg: "#6C47FF", fg: "#FFFFFF", mark: "Ck", tokens: ["clerk"] },
  { name: "Sentry", bg: "#362D59", fg: "#FFFFFF", mark: "Sn", tokens: ["sentry"] },
  { name: "Datadog", bg: "#632CA6", fg: "#FFFFFF", mark: "Dd", tokens: ["datadog"] },
  { name: "GitLab", bg: "#FC6D26", fg: "#FFFFFF", mark: "GL", tokens: ["gitlab", "glpat"] },
  { name: "npm", bg: "#CB3837", fg: "#FFFFFF", mark: "npm", tokens: ["npm", "npm_"] },
  { name: "Notion", bg: "#111827", fg: "#FFFFFF", mark: "N", tokens: ["notion"] },
  { name: "Fly.io", bg: "#7C3AED", fg: "#FFFFFF", mark: "Fy", tokens: ["fly.io", "flyio"] },
  { name: "Shopify", bg: "#95BF47", fg: "#FFFFFF", mark: "Sh", tokens: ["shopify"] },
  { name: "Perplexity", bg: "#0891B2", fg: "#FFFFFF", mark: "Px", tokens: ["perplexity"] },
  { name: "ElevenLabs", bg: "#111827", fg: "#FFFFFF", mark: "11", tokens: ["elevenlabs", "eleven labs"] },
  { name: "Cohere", bg: "#39594D", fg: "#FFFFFF", mark: "Co", tokens: ["cohere"] },
  { name: "Resend", bg: "#2563EB", fg: "#FFFFFF", mark: "Re", tokens: ["resend", "sendgrid", "postmark"] },
  { name: "SSH Key", bg: "#7C3AED", fg: "#FFFFFF", mark: "🔑", tokens: ["ssh", "gpg", "pem", "rsa", "private"] },
  { name: "Password", bg: "#4F46E5", fg: "#FFFFFF", mark: "••", tokens: ["password", "login"] },
];

export const DEFAULT_VAULT_BRAND: VaultBrandDef = {
  name: "Vault",
  bg: "#10B981",
  fg: "#FFFFFF",
  mark: "NV",
  tokens: [],
};

export function detectVaultBrand(input: string): VaultBrandDef {
  const lower = input.toLowerCase();
  for (const brand of VAULT_BRANDS) {
    if (brand.name === "OpenAI") continue;
    if (brand.tokens.some((t) => lower.includes(t))) {
      return brand;
    }
  }
  if (lower.includes("openai") || lower.includes("chatgpt") || lower.includes("gpt") || lower.includes("sk-")) {
    return VAULT_BRANDS.find((b) => b.name === "OpenAI") ?? DEFAULT_VAULT_BRAND;
  }
  return DEFAULT_VAULT_BRAND;
}

export interface SoundCueDef {
  id: string;
  label: string;
  macSound: string;
  freq: number;
  freqEnd: number;
  duration: number;
  type: "sine" | "triangle";
  color: string;
}

export const SOUND_CUES: SoundCueDef[] = [
  { id: "text", label: "Text", macSound: "Tink", freq: 940, freqEnd: 1120, duration: 0.06, type: "sine", color: "#64748B" },
  { id: "code", label: "Code & SQL", macSound: "Morse", freq: 620, freqEnd: 740, duration: 0.07, type: "triangle", color: "#2563EB" },
  { id: "data", label: "JSON & API", macSound: "Ping", freq: 1080, freqEnd: 1320, duration: 0.09, type: "sine", color: "#F59E0B" },
  { id: "url", label: "Links & URLs", macSound: "Pop", freq: 480, freqEnd: 880, duration: 0.07, type: "sine", color: "#0EA5E9" },
  { id: "image", label: "Images", macSound: "Glass", freq: 1320, freqEnd: 1760, duration: 0.11, type: "sine", color: "#F43F5E" },
  { id: "file", label: "Files & PDF", macSound: "Bottle", freq: 380, freqEnd: 520, duration: 0.08, type: "triangle", color: "#4F46E5" },
  { id: "color", label: "Colors", macSound: "Purr", freq: 320, freqEnd: 410, duration: 0.09, type: "sine", color: "#7C3AED" },
  { id: "shell", label: "Terminal", macSound: "Submarine", freq: 240, freqEnd: 190, duration: 0.11, type: "sine", color: "#10B981" },
  { id: "vault", label: "Vault Secret", macSound: "Hero", freq: 523.25, freqEnd: 783.99, duration: 0.16, type: "triangle", color: "#059669" },
  { id: "delete", label: "Delete", macSound: "Blow", freq: 420, freqEnd: 140, duration: 0.11, type: "triangle", color: "#F43F5E" },
];

export const AI_ACTIONS: { label: string; group: string }[] = [
  { label: "Polish", group: "Text" },
  { label: "Summarize", group: "Text" },
  { label: "Smart Title", group: "Organize" },
  { label: "Classify", group: "Organize" },
  { label: "Explain", group: "Code" },
  { label: "Ask AI", group: "Q&A" },
  { label: "Add Comments", group: "Code" },
  { label: "Explain Schema", group: "JSON" },
  { label: "Generate Model", group: "JSON" },
  { label: "Explain Flags", group: "Shell" },
  { label: "Check Safety", group: "Shell" },
  { label: "Describe (Alt Text)", group: "Image" },
  { label: "Redact Sensitive", group: "Privacy" },
  { label: "Key Points", group: "Text" },
  { label: "Rename Suggestion", group: "Files" },
  { label: "Rewrite / Polish", group: "Text" },
  { label: "Fix Grammar", group: "Text" },
  { label: "Suggest Palette", group: "Color" },
  { label: "Accessibility Check", group: "Color" },
];

export interface PolishLanguageDef {
  id: string;
  name: string;
  code: string;
  group: "System" | "English" | "India" | "Popular";
  beta?: boolean;
}

export const POLISH_LANGUAGES: PolishLanguageDef[] = [
  { id: "system", name: "System Language (Auto-Detected)", code: "EN-IN", group: "System" },
  { id: "en-in", name: "Indian English", code: "EN-IN", group: "English" },
  { id: "en-us", name: "US English", code: "EN-US", group: "English" },
  { id: "en-gb", name: "UK English", code: "EN-GB", group: "English" },
  { id: "en-au", name: "Australian English", code: "EN-AU", group: "English" },
  { id: "hi-en", name: "Hinglish", code: "HI-EN", group: "India", beta: true },
  { id: "hi", name: "Hindi", code: "HI", group: "India", beta: true },
  { id: "es", name: "Spanish", code: "ES", group: "Popular" },
  { id: "fr", name: "French", code: "FR", group: "Popular" },
  { id: "de", name: "German", code: "DE", group: "Popular" },
  { id: "it", name: "Italian", code: "IT", group: "Popular" },
  { id: "pt", name: "Portuguese", code: "PT", group: "Popular" },
  { id: "nl", name: "Dutch", code: "NL", group: "Popular" },
  { id: "tr", name: "Turkish", code: "TR", group: "Popular" },
  { id: "vi", name: "Vietnamese", code: "VI", group: "Popular" },
  { id: "ja", name: "Japanese", code: "JA", group: "Popular" },
  { id: "ko", name: "Korean", code: "KO", group: "Popular" },
  { id: "zh-cn", name: "Chinese (Simplified)", code: "ZH-CN", group: "Popular" },
  { id: "zh-tw", name: "Chinese (Traditional)", code: "ZH-TW", group: "Popular" },
  { id: "da", name: "Danish", code: "DA", group: "Popular" },
  { id: "nb", name: "Norwegian", code: "NB", group: "Popular" },
  { id: "sv", name: "Swedish", code: "SV", group: "Popular" },
];

export interface PolishDemoSample {
  id: string;
  label: string;
  app: string;
  original: string;
  outputs: Record<string, string>;
}

export const POLISH_DEMO_SAMPLES: PolishDemoSample[] = [
  {
    id: "slack",
    label: "Slack",
    app: "Slack",
    original: "hi bro pls check the pr before eod and update the color chart",
    outputs: {
      system: "Hello, could you please review the PR before EOD and update the colour chart?",
      "en-in": "Hello, could you please review the PR before EOD and update the colour chart?",
      "en-us": "Hello, could you please review the PR before EOD and update the color chart?",
      "en-gb": "Hello, could you please review the PR before EOD and update the colour chart?",
      "en-au": "Hello, could you please review the PR before EOD and update the colour chart?",
      "hi-en": "Namaste, please EOD se pehle PR review kar lijiye aur colour chart update kar dijiye.",
      hi: "नमस्कार, कृपया ईओडी से पहले पीआर की समीक्षा कर लें और कलर चार्ट अपडेट कर दें।",
    },
  },
  {
    id: "whatsapp",
    label: "WhatsApp",
    app: "WhatsApp",
    original: "i am reachng office in 10 mins pls start the meeting without me",
    outputs: {
      system: "I will be reaching the office in 10 minutes. Please start the meeting without me.",
      "en-in": "I will be reaching the office in 10 minutes. Please start the meeting without me.",
      "en-us": "I will arrive at the office in 10 minutes. Please start the meeting without me.",
      "en-gb": "I will arrive at the office in 10 minutes. Please start the meeting without me.",
      "en-au": "I will arrive at the office in 10 minutes. Please start the meeting without me.",
      "hi-en": "Main 10 minutes mein office pahunch raha hoon. Please mere bina meeting start kar dijiye.",
      hi: "मैं 10 मिनट में कार्यालय पहुँच रहा हूँ। कृपया मेरे बिना बैठक शुरू कर दें।",
    },
  },
  {
    id: "email",
    label: "Email",
    app: "Mail",
    original: "thanks for sending invoice we will organize payment of ₹50,000 by tomorrow",
    outputs: {
      system: "Thank you for sending the invoice. We will organise the payment of ₹50,000 by tomorrow.",
      "en-in": "Thank you for sending the invoice. We will organise the payment of ₹50,000 by tomorrow.",
      "en-us": "Thank you for sending the invoice. We will organize the payment of ₹50,000 by tomorrow.",
      "en-gb": "Thank you for sending the invoice. We will organise the payment of ₹50,000 by tomorrow.",
      "en-au": "Thank you for sending the invoice. We will organise the payment of ₹50,000 by tomorrow.",
      "hi-en": "Invoice bhejne ke liye shukriya. Hum kal tak ₹50,000 ka payment organise kar denge.",
      hi: "इनवॉइस भेजने के लिए धन्यवाद। हम कल तक ₹50,000 का भुगतान कर देंगे।",
    },
  },
];

export interface ProfileDef {
  id: "developer" | "designer" | "student" | "general";
  name: string;
  tagline: string;
  filters: string[];
  collections: { name: string; color: string; count: number }[];
}

export const PROFILES: ProfileDef[] = [
  {
    id: "developer",
    name: "Developer",
    tagline: "Code, JSON, JWT, SQL & API collections",
    filters: ["All", "Code", "Data", "Web", "Media", "System"],
    collections: [
      { name: "Code & Snippets", color: "#5E5CE6", count: 42 },
      { name: "API & Data", color: "#0A84FF", count: 29 },
      { name: "Queries & Database", color: "#30D158", count: 16 },
      { name: "Terminal & Git", color: "#FF9F0A", count: 21 },
      { name: "Config & Environment", color: "#64D2FF", count: 11 },
      { name: "Errors & Logs", color: "#FF453A", count: 8 },
      { name: "Docs & Notes", color: "#AC8E68", count: 6 },
    ],
  },
  {
    id: "designer",
    name: "Designer",
    tagline: "Colors, images, screenshots & UI references",
    filters: ["All", "Media", "Web", "System"],
    collections: [
      { name: "Colors & Tokens", color: "#FF375F", count: 34 },
      { name: "Typography & Copy", color: "#5E5CE6", count: 19 },
      { name: "Specs & Layout", color: "#0A84FF", count: 14 },
      { name: "Assets & Vector", color: "#30D158", count: 22 },
      { name: "Prompts & Ideas", color: "#FF9F0A", count: 12 },
      { name: "Accessibility Notes", color: "#64D2FF", count: 7 },
    ],
  },
  {
    id: "student",
    name: "Student",
    tagline: "Study notes, PDFs, research links & AI summaries",
    filters: ["All", "Web", "Media", "System"],
    collections: [
      { name: "Notes & Definitions", color: "#0A84FF", count: 38 },
      { name: "Formulas & Equations", color: "#5E5CE6", count: 15 },
      { name: "Citations & References", color: "#FF9F0A", count: 27 },
      { name: "Writing & Drafts", color: "#30D158", count: 18 },
      { name: "Code & Lab Work", color: "#64D2FF", count: 11 },
      { name: "Study & Assignments", color: "#BF5AF2", count: 9 },
    ],
  },
  {
    id: "general",
    name: "General",
    tagline: "Simple history, files, links & quick notes",
    filters: ["All", "Web", "Media", "System"],
    collections: [
      { name: "Messages & Email", color: "#0A84FF", count: 24 },
      { name: "Addresses & Places", color: "#FF375F", count: 9 },
      { name: "Contacts & Numbers", color: "#30D158", count: 15 },
      { name: "Receipts & IDs", color: "#FF9F0A", count: 12 },
      { name: "Travel & Bookings", color: "#5E5CE6", count: 6 },
      { name: "Notes & Quotes", color: "#64D2FF", count: 18 },
    ],
  },
];

export const EXCLUDED_PASSWORD_MANAGERS = [
  "1Password",
  "Bitwarden",
  "Apple Keychain Access",
  "Dashlane",
];

export interface DemoClip {
  id: string;
  title: string;
  preview: string;
  kind: "code" | "json" | "url" | "sql" | "shell" | "color" | "jwt" | "secret";
  group: "Code" | "Data" | "Web" | "Media" | "System";
  badge: string;
  color: string;
  app: string;
  time: string;
  pinned?: boolean;
  isSecret?: boolean;
  brand?: string;
}

export const DEMO_CLIPS: DemoClip[] = [
  {
    id: "clip-1",
    title: "useClipboardShortcut.ts",
    preview: "const handler = (e: KeyboardEvent) => e.metaKey && e.shiftKey",
    kind: "code",
    group: "Code",
    badge: "CODE",
    color: "#BF5AF2",
    app: "Cursor",
    time: "Just now",
    pinned: true,
  },
  {
    id: "clip-2",
    title: "GET /v1/clips response",
    preview: '{ "count": 48, "storage": "local", "encrypted": true }',
    kind: "json",
    group: "Data",
    badge: "JSON",
    color: "#30D158",
    app: "Proxyman",
    time: "2 mins ago",
    pinned: true,
  },
  {
    id: "clip-3",
    title: "https://developer.apple.com/documentation/cryptokit",
    preview: "https://developer.apple.com/documentation/cryptokit?utm_source=x",
    kind: "url",
    group: "Web",
    badge: "URL",
    color: "#5AC8FA",
    app: "Safari",
    time: "6 mins ago",
  },
  {
    id: "clip-4",
    title: "docker compose up --build -d",
    preview: "docker compose up --build -d && docker compose logs -f api",
    kind: "shell",
    group: "Code",
    badge: "SHELL",
    color: "#FF9F0A",
    app: "Terminal",
    time: "11 mins ago",
  },
  {
    id: "clip-5",
    title: "#2563EB · Royal Blue",
    preview: "#2563EB · rgb(37, 99, 235) · AAA 5.17:1",
    kind: "color",
    group: "Media",
    badge: "COLOR",
    color: "#FF375F",
    app: "Figma",
    time: "18 mins ago",
  },
  {
    id: "clip-6",
    title: "SELECT id, email FROM users",
    preview: "SELECT id, email FROM users WHERE active = true LIMIT 25;",
    kind: "sql",
    group: "Data",
    badge: "SQL",
    color: "#0A84FF",
    app: "TablePlus",
    time: "26 mins ago",
  },
  {
    id: "clip-7",
    title: "eyJhbGciOiJIUzI1NiIs…",
    preview: "JWT · sub: dev_01 · exp: Valid · Unsigned decode",
    kind: "jwt",
    group: "Data",
    badge: "JWT",
    color: "#FF9F0A",
    app: "Postman",
    time: "34 mins ago",
  },
];

export const DEMO_VAULT_SECRETS = [
  {
    id: "sec-1",
    title: "Anthropic Production Key",
    masked: "•••••••••••••••9f2c",
    plaintext: "demo_anthropic_placeholder_9f2c_not_a_key",
    tag: "API Key",
    app: "Terminal",
    time: "4 mins ago",
  },
  {
    id: "sec-2",
    title: "Stripe Live Secret",
    masked: "•••••••••••••••4x8k",
    plaintext: "demo_stripe_placeholder_4x8k_not_a_key",
    tag: "Payment Key",
    app: "Safari",
    time: "19 mins ago",
  },
  {
    id: "sec-3",
    title: "GitHub Fine-Grained PAT",
    masked: "•••••••••••••••7pQr",
    plaintext: "demo_github_placeholder_7pQr_not_a_token",
    tag: "Token",
    app: "Cursor",
    time: "1 hr ago",
  },
  {
    id: "sec-4",
    title: "AWS Access Key ID",
    masked: "•••••••••••••••Q72M",
    plaintext: "demo_aws_placeholder_Q72M_not_a_key",
    tag: "Cloud Key",
    app: "iTerm2",
    time: "Yesterday",
  },
];

export interface FaqItem {
  q: string;
  a: string;
}

export const FAQ_ITEMS: FaqItem[] = [
  {
    q: "Does NotchVault send my clipboard to the cloud?",
    a: "Never. Zero clipboard uploads, zero analytics, and zero third-party packages. History, collections, images, and settings stay strictly on disk under ~/Library/Application Support/NotchVault. Optional update checks contact GitHub Releases over HTTPS only and can be turned off in About.",
  },
  {
    q: "How are passwords and API keys protected?",
    a: "Detected secrets are automatically encrypted with AES-256-GCM using a 256-bit key stored in macOS Keychain (kSecAttrAccessibleWhenUnlockedThisDeviceOnly). Previews stay masked, reveal requires Touch ID or your Mac password, Vault copy auto-clears after 30 seconds, and on-device AI is always disabled for Vault items.",
  },
  {
    q: "Does it work on Macs without a physical notch?",
    a: "Yes. NotchVault detects display geometry via NSScreen and renders cleanly as a sleek top-edge pill on external monitors and non-notch Macs, adapting seamlessly across display changes, Spaces, and full-screen apps.",
  },
  {
    q: "What macOS version and dependencies does it require?",
    a: "NotchVault requires macOS 14.0 (Sonoma) or later and is built natively in Swift 6 with SwiftUI and AppKit — zero third-party runtime or build dependencies.",
  },
  {
    q: "Is NotchVault free and open source?",
    a: "Yes. Released under the MIT License by Sunny Sahsi. You can inspect every line, run swift test, and package your own signed .app bundle using ./scripts/package-app.sh.",
  },
  {
    q: "How does On-Device Text Polish work?",
    a: "Copy plain text from Slack, WhatsApp, email, or any app and Apple Intelligence rewrites it politely with proper capitalisation, no em-dashes, and no added emojis. Suggest on Copy leaves your clipboard untouched until you click Use & Copy (with Undo), or press ⌘⇧P anytime. Zero cloud uploads and zero Accessibility permissions required.",
  },
  {
    q: "Does JWT decoding verify the cryptographic signature?",
    a: "No. JWT inspection decodes Base64URL header and payload fields strictly on-device for readability and expiry checks. NotchVault explicitly warns that signatures are not verified.",
  },
];

export const SYSTEM_SHORTCUT_CONFLICTS: Record<string, string> = {
  "⌘C": "Conflicts with Copy (⌘C)",
  "⌘V": "Conflicts with Paste (⌘V)",
  "⌘X": "Conflicts with Cut (⌘X)",
  "⌘Z": "Conflicts with Undo (⌘Z)",
  "⌘A": "Conflicts with Select All (⌘A)",
  "⌘Q": "Conflicts with Quit (⌘Q)",
  "⌘W": "Conflicts with Close Window (⌘W)",
  "⌘Tab": "Conflicts with App Switcher (⌘Tab)",
  "⌘Space": "Conflicts with Spotlight (⌘Space)",
  "⌘⇧3": "Conflicts with Screenshot (⌘⇧3)",
  "⌘⇧4": "Conflicts with Screenshot Selection (⌘⇧4)",
  "⌘⇧5": "Conflicts with Screenshot Toolbar (⌘⇧5)",
};

export type VideoKind = "trailer" | "detailed";
