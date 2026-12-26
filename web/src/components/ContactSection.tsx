"use client";

import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import {
  AlertCircle,
  ArrowUpRight,
  Bug,
  Check,
  Copy,
  Mail,
  Send,
  ShieldCheck,
} from "lucide-react";
import {
  CONTACT_EMAIL,
  GITHUB_URL,
  LINKEDIN_URL,
  REPO_URL,
  TWITTER_URL,
} from "@/lib/data";

type FieldName = "name" | "email" | "message";
type FieldErrors = Partial<Record<FieldName, string>>;

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function validateField(field: FieldName, value: string): string | undefined {
  const trimmed = value.trim();
  if (field === "name") {
    if (!trimmed) return "Please enter your name.";
    if (trimmed.length < 2) return "Name must be at least 2 characters.";
    if (trimmed.length > 100) return "Name must be 100 characters or fewer.";
    return undefined;
  }
  if (field === "email") {
    if (!trimmed) return "Please enter your email address.";
    if (trimmed.length > 254 || !EMAIL_RE.test(trimmed)) {
      return "Enter an email like you@example.com.";
    }
    return undefined;
  }
  if (!trimmed) return "Please enter a message.";
  if (trimmed.length < 10) return "Message must be at least 10 characters.";
  if (trimmed.length > 2000) return "Message must be 2,000 characters or fewer.";
  return undefined;
}

function GithubGlyph({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 24 24" fill="currentColor" className={className} aria-hidden="true">
      <path d="M12 .5C5.65.5.5 5.65.5 12a11.5 11.5 0 0 0 7.86 10.92c.58.1.79-.25.79-.56v-2c-3.2.7-3.87-1.37-3.87-1.37-.52-1.33-1.28-1.68-1.28-1.68-1.05-.72.08-.7.08-.7 1.16.08 1.77 1.2 1.77 1.2 1.03 1.76 2.7 1.25 3.36.96.1-.75.4-1.26.73-1.55-2.55-.29-5.23-1.28-5.23-5.68 0-1.26.45-2.28 1.19-3.09-.12-.29-.52-1.46.11-3.05 0 0 .97-.31 3.18 1.18a11 11 0 0 1 5.8 0c2.2-1.49 3.17-1.18 3.17-1.18.63 1.59.24 2.76.12 3.05.74.81 1.19 1.83 1.19 3.09 0 4.41-2.69 5.38-5.25 5.67.42.36.79 1.07.79 2.15v3.19c0 .31.21.67.8.56A11.5 11.5 0 0 0 23.5 12C23.5 5.65 18.35.5 12 .5Z" />
    </svg>
  );
}

function LinkedinGlyph({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 24 24" fill="currentColor" className={className} aria-hidden="true">
      <path d="M19 3A2 2 0 0 1 21 5v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h14Zm-.5 15.5v-5.3a3.26 3.26 0 0 0-3.26-3.26c-.85 0-1.84.52-2.28 1.3v-1.11h-2.79v8.37h2.79v-4.93c0-.77.62-1.4 1.39-1.4a1.4 1.4 0 0 1 1.4 1.4v4.93h2.75ZM6.88 8.56a1.68 1.68 0 0 0 1.68-1.68c0-.93-.75-1.69-1.68-1.69a1.69 1.69 0 0 0-1.69 1.69c0 .93.76 1.68 1.69 1.68Zm1.39 9.94v-8.37H5.5v8.37h2.77Z" />
    </svg>
  );
}

function TwitterGlyph({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 24 24" fill="currentColor" className={className} aria-hidden="true">
      <path d="M18.244 2.25h3.308l-7.227 8.26 8.502 11.24H16.17l-5.214-6.817L4.99 21.75H1.68l7.73-8.835L1.254 2.25H8.08l4.713 6.231Zm-1.161 17.52h1.833L7.084 4.126H5.117Z" />
    </svg>
  );
}

export function ContactSection() {
  const [copied, setCopied] = useState(false);
  const [status, setStatus] = useState<"idle" | "submitting" | "success" | "error">("idle");
  const [errorMessage, setErrorMessage] = useState("");
  const [announcement, setAnnouncement] = useState("");
  const [touched, setTouched] = useState<Partial<Record<FieldName, boolean>>>({});
  const [errors, setErrors] = useState<FieldErrors>({});
  const [formData, setFormData] = useState({
    name: "",
    email: "",
    message: "",
    honeypot: "",
  });

  const nameRef = useRef<HTMLInputElement>(null);
  const emailRef = useRef<HTMLInputElement>(null);
  const messageRef = useRef<HTMLTextAreaElement>(null);
  const announceTimerRef = useRef<number | null>(null);
  const copyTimerRef = useRef<number | null>(null);

  useEffect(() => {
    return () => {
      if (announceTimerRef.current) window.clearTimeout(announceTimerRef.current);
      if (copyTimerRef.current) window.clearTimeout(copyTimerRef.current);
    };
  }, []);

  const announcePolitely = (text: string, delayMs = 0) => {
    if (announceTimerRef.current) window.clearTimeout(announceTimerRef.current);
    setAnnouncement("");
    announceTimerRef.current = window.setTimeout(() => {
      setAnnouncement(text);
    }, delayMs);
  };

  const handleCopyEmail = () => {
    navigator.clipboard?.writeText(CONTACT_EMAIL).catch(() => {});
    setCopied(true);
    announcePolitely("Email address copied to clipboard.");
    if (copyTimerRef.current) window.clearTimeout(copyTimerRef.current);
    copyTimerRef.current = window.setTimeout(() => setCopied(false), 2500);
  };

  const handleChange = (field: FieldName, value: string) => {
    setFormData((prev) => ({ ...prev, [field]: value }));
    if (errors[field] && !validateField(field, value)) {
      setErrors((prev) => ({ ...prev, [field]: undefined }));
    }
    if (status === "error") setStatus("idle");
  };

  const handleBlur = (field: FieldName) => {
    if (!formData[field] && !touched[field]) return;
    setTouched((prev) => ({ ...prev, [field]: true }));
    const fieldError = validateField(field, formData[field]);
    setErrors((prev) => ({ ...prev, [field]: fieldError }));
    if (fieldError) {
      const label =
        field === "name" ? "Your name" : field === "email" ? "Email address" : "Message";
      announcePolitely(`${label}: ${fieldError}`, 400);
    }
  };

  const handleSubmit = async (e: React.FormEvent<HTMLFormElement>) => {
    e.preventDefault();

    if (formData.honeypot.trim().length > 0) {
      setStatus("success");
      return;
    }

    const nextErrors: FieldErrors = {
      name: validateField("name", formData.name),
      email: validateField("email", formData.email),
      message: validateField("message", formData.message),
    };
    setTouched({ name: true, email: true, message: true });
    setErrors(nextErrors);

    const firstInvalid: FieldName | undefined = (
      ["name", "email", "message"] as FieldName[]
    ).find((key) => Boolean(nextErrors[key]));

    if (firstInvalid) {
      const refMap = { name: nameRef, email: emailRef, message: messageRef };
      refMap[firstInvalid].current?.focus();
      return;
    }

    setStatus("submitting");
    setErrorMessage("");

    try {
      const res = await fetch("/api/contact", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          name: formData.name.trim(),
          email: formData.email.trim(),
          message: formData.message.trim(),
          honeypot: formData.honeypot,
        }),
      });

      const data = (await res.json().catch(() => ({}))) as {
        error?: string;
        field?: FieldName;
      };

      if (!res.ok) {
        if (data.field && data.error) {
          setErrors((prev) => ({ ...prev, [data.field as FieldName]: data.error }));
          const refMap = { name: nameRef, email: emailRef, message: messageRef };
          refMap[data.field].current?.focus();
          setStatus("idle");
          return;
        }
        throw new Error(data.error || "Failed to send message. Please try again.");
      }

      setStatus("success");
      setFormData({ name: "", email: "", message: "", honeypot: "" });
      setErrors({});
      setTouched({});
      announcePolitely(
        "Message received! Thanks for reaching out, Sunny will get back to you shortly."
      );
    } catch (err: unknown) {
      const msg =
        err instanceof Error
          ? err.message
          : "An unexpected error occurred. Please try again.";
      setStatus("error");
      setErrorMessage(msg);
      announcePolitely(msg);
    }
  };

  const resetForm = () => {
    setStatus("idle");
    setErrorMessage("");
    setErrors({});
    setTouched({});
    window.setTimeout(() => nameRef.current?.focus(), 0);
  };

  const messageLength = formData.message.length;
  const fieldBaseClasses =
    "w-full min-h-[46px] rounded-xl border bg-[#F8FAFE] px-3.5 py-2.5 text-base sm:text-[14.5px] text-slate-900 placeholder:text-slate-400 transition-[border-color,background-color,box-shadow] duration-150 focus:outline-none focus-visible:outline-none focus:border-[#2563EB] focus:bg-white focus:ring-[3px] focus:ring-[#2563EB]/15";

  return (
    <section
      id="contact"
      aria-labelledby="contact-heading"
      className="bg-porcelain-grid scroll-mt-14 px-4 py-16 sm:px-6 lg:px-8 lg:py-24"
    >
      <div aria-live="polite" className="visually-hidden">
        {announcement}
      </div>

      <div className="mx-auto max-w-5xl">
        <div className="nv-card-light relative overflow-hidden rounded-[28px]">
          {/* Subtle top-left Royal Blue ambient glow matching DownloadSection */}
          <div
            aria-hidden="true"
            className="pointer-events-none absolute -left-24 -top-24 h-64 w-64 rounded-full bg-[#2563EB]/10 blur-3xl"
          />

          <div className="relative grid grid-cols-1 lg:grid-cols-12">
            {/* Left Info Rail */}
            <div className="flex flex-col border-b border-slate-200/80 bg-[#F8FAFE]/85 p-7 sm:p-9 lg:col-span-5 lg:border-b-0 lg:border-r lg:p-10">
              <div>
                <div className="mb-4 inline-flex items-center gap-2 rounded-full border border-[#10B981]/25 bg-[#10B981]/10 px-3 py-1 font-mono text-[11px] font-semibold text-[#047857]">
                  <span
                    className="h-1.5 w-1.5 rounded-full bg-[#10B981]"
                    aria-hidden="true"
                  />
                  <span>Replies in 24–48 hrs</span>
                </div>

                <h2
                  id="contact-heading"
                  className="text-3xl font-extrabold tracking-[-0.035em] text-slate-900"
                >
                  Get in touch
                </h2>
                <p className="mt-2.5 text-sm leading-relaxed text-slate-600">
                  Questions about NotchVault, feature ideas, bug reports, or
                  collaboration? Reach Sunny directly or send a note.
                </p>

                {/* Direct Email Card */}
                <div className="mt-6 flex items-center justify-between gap-2.5 rounded-2xl border border-slate-200/90 bg-white p-3.5 shadow-[0_1px_2px_rgba(15,23,42,0.03)]">
                  <div className="flex min-w-0 items-center gap-3">
                    <span className="inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-[#2563EB]/10 text-[#2563EB]">
                      <Mail size={16} aria-hidden="true" />
                    </span>
                    <div className="min-w-0">
                      <span className="block text-[11px] font-medium text-slate-500">
                        Direct email
                      </span>
                      <a
                        href={`mailto:${CONTACT_EMAIL}`}
                        className="block truncate font-mono text-[13px] font-semibold text-slate-900 transition-colors hover:text-[#2563EB]"
                      >
                        {CONTACT_EMAIL}
                      </a>
                    </div>
                  </div>

                  <button
                    type="button"
                    onClick={handleCopyEmail}
                    aria-label={copied ? "Email copied" : "Copy email address"}
                    className={`inline-flex h-8 shrink-0 items-center gap-1.5 rounded-lg border px-2.5 text-xs font-semibold transition-colors ${
                      copied
                        ? "border-[#10B981]/35 bg-[#10B981]/10 text-[#059669]"
                        : "border-slate-200 bg-[#F8FAFE] text-slate-700 hover:border-[#2563EB]/40 hover:text-[#2563EB]"
                    }`}
                  >
                    {copied ? (
                      <>
                        <Check size={13} aria-hidden="true" />
                        <span>Copied</span>
                      </>
                    ) : (
                      <>
                        <Copy size={13} aria-hidden="true" />
                        <span>Copy</span>
                      </>
                    )}
                  </button>
                </div>

                {/* Quick Helpful Links */}
                <div className="mt-4 space-y-2">
                  <a
                    href={`${REPO_URL}/issues`}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="group flex items-center justify-between rounded-xl px-2.5 py-2 text-xs font-medium text-slate-600 transition-colors hover:bg-white hover:text-slate-900"
                  >
                    <span className="flex items-center gap-2.5">
                      <Bug size={14} className="text-slate-400 group-hover:text-[#2563EB]" aria-hidden="true" />
                      <span>Report a bug on GitHub Issues</span>
                    </span>
                    <ArrowUpRight size={13} className="text-slate-400 transition-transform group-hover:-translate-y-0.5 group-hover:translate-x-0.5 group-hover:text-[#2563EB]" aria-hidden="true" />
                  </a>
                  <Link
                    href="/security"
                    className="group flex items-center justify-between rounded-xl px-2.5 py-2 text-xs font-medium text-slate-600 transition-colors hover:bg-white hover:text-slate-900"
                  >
                    <span className="flex items-center gap-2.5">
                      <ShieldCheck size={14} className="text-slate-400 group-hover:text-[#10B981]" aria-hidden="true" />
                      <span>Private security disclosures</span>
                    </span>
                    <ArrowUpRight size={13} className="text-slate-400 transition-transform group-hover:-translate-y-0.5 group-hover:translate-x-0.5 group-hover:text-[#2563EB]" aria-hidden="true" />
                  </Link>
                </div>
              </div>

              {/* Online Profiles anchored cleanly to bottom */}
              <div className="mt-8 border-t border-slate-200/80 pt-5 lg:mt-auto">
                <span className="mb-2.5 block text-[11px] font-medium text-slate-500">
                  Elsewhere
                </span>
                <div className="flex flex-wrap items-center gap-2">
                  <a
                    href={GITHUB_URL}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex h-9 items-center gap-1.5 rounded-lg border border-slate-200/90 bg-white px-3 text-xs font-semibold text-slate-700 transition-colors hover:border-[#2563EB]/40 hover:text-[#2563EB]"
                  >
                    <GithubGlyph className="h-3.5 w-3.5" />
                    <span>GitHub</span>
                  </a>
                  <a
                    href={LINKEDIN_URL}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex h-9 items-center gap-1.5 rounded-lg border border-slate-200/90 bg-white px-3 text-xs font-semibold text-slate-700 transition-colors hover:border-[#2563EB]/40 hover:text-[#2563EB]"
                  >
                    <LinkedinGlyph className="h-3.5 w-3.5" />
                    <span>LinkedIn</span>
                  </a>
                  <a
                    href={TWITTER_URL}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex h-9 items-center gap-1.5 rounded-lg border border-slate-200/90 bg-white px-3 text-xs font-semibold text-slate-700 transition-colors hover:border-[#2563EB]/40 hover:text-[#2563EB]"
                  >
                    <TwitterGlyph className="h-3.5 w-3.5" />
                    <span>X</span>
                  </a>
                </div>
              </div>
            </div>

            {/* Right Form Panel */}
            <div className="bg-white p-7 sm:p-9 lg:col-span-7 lg:p-10">
              <div className="mb-6">
                <h3
                  id="contact-form-heading"
                  className="text-xl font-bold tracking-[-0.02em] text-slate-900"
                >
                  Send a message
                </h3>
                <p className="mt-1 text-sm text-slate-500">
                  All fields are required. Your message goes straight to Sunny&apos;s inbox.
                </p>
              </div>

              {status === "success" ? (
                <div
                  role="status"
                  className="flex min-h-[280px] flex-col items-center justify-center rounded-2xl border border-[#10B981]/30 bg-[#10B981]/[0.07] px-6 py-10 text-center"
                >
                  <div className="mb-3 inline-flex h-12 w-12 items-center justify-center rounded-full bg-[#10B981]/15 text-[#059669]">
                    <Check size={24} strokeWidth={2.5} aria-hidden="true" />
                  </div>
                  <h4 className="text-lg font-bold text-slate-900">
                    Message received
                  </h4>
                  <p className="mt-1.5 max-w-sm text-sm text-slate-600">
                    Thanks for reaching out — Sunny will get back to you shortly.
                  </p>
                  <button
                    type="button"
                    onClick={resetForm}
                    className="mt-5 inline-flex h-9 items-center rounded-full border border-slate-200 bg-white px-4 text-xs font-semibold text-slate-800 shadow-xs transition-colors hover:border-[#2563EB]/40 hover:text-[#2563EB]"
                  >
                    Send another message
                  </button>
                </div>
              ) : (
                <form
                  action="/api/contact"
                  method="POST"
                  noValidate
                  aria-labelledby="contact-form-heading"
                  onSubmit={handleSubmit}
                  className="space-y-5"
                >
                  {/* Honeypot field hidden from real users & assistive tech */}
                  <div className="hidden" aria-hidden="true">
                    <label htmlFor="website-trap">Leave this field empty</label>
                    <input
                      id="website-trap"
                      type="text"
                      name="website-trap"
                      value={formData.honeypot}
                      onChange={(e) =>
                        setFormData((prev) => ({ ...prev, honeypot: e.target.value }))
                      }
                      tabIndex={-1}
                      autoComplete="off"
                    />
                  </div>

                  {/* Name & Email Side-by-Side */}
                  <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                    <div>
                      <label
                        htmlFor="contact-name"
                        className="mb-1.5 block text-[13px] font-semibold text-slate-700"
                      >
                        Your name
                        <span aria-hidden="true" className="ml-0.5 text-[#E11D48]">
                          *
                        </span>
                      </label>
                      <input
                        ref={nameRef}
                        id="contact-name"
                        name="name"
                        type="text"
                        required
                        minLength={2}
                        maxLength={100}
                        autoComplete="name"
                        enterKeyHint="next"
                        placeholder="Jane Doe"
                        value={formData.name}
                        onChange={(e) => handleChange("name", e.target.value)}
                        onBlur={() => handleBlur("name")}
                        aria-invalid={Boolean(errors.name)}
                        aria-describedby={errors.name ? "contact-name-error" : undefined}
                        className={`${fieldBaseClasses} ${
                          errors.name
                            ? "border-[#E11D48] bg-rose-50/60 focus:border-[#E11D48] focus:ring-[#E11D48]/15"
                            : "border-slate-200/95 hover:border-slate-300"
                        }`}
                      />
                      {errors.name && (
                        <p
                          id="contact-name-error"
                          className="mt-1.5 flex items-center gap-1.5 text-xs font-medium text-[#BE123C]"
                        >
                          <AlertCircle size={13} className="shrink-0" aria-hidden="true" />
                          <span>{errors.name}</span>
                        </p>
                      )}
                    </div>

                    <div>
                      <label
                        htmlFor="contact-email"
                        className="mb-1.5 block text-[13px] font-semibold text-slate-700"
                      >
                        Email address
                        <span aria-hidden="true" className="ml-0.5 text-[#E11D48]">
                          *
                        </span>
                      </label>
                      <input
                        ref={emailRef}
                        id="contact-email"
                        name="email"
                        type="email"
                        required
                        maxLength={254}
                        autoComplete="email"
                        autoCorrect="off"
                        autoCapitalize="none"
                        spellCheck={false}
                        enterKeyHint="next"
                        placeholder="jane@example.com"
                        value={formData.email}
                        onChange={(e) => handleChange("email", e.target.value)}
                        onBlur={() => handleBlur("email")}
                        aria-invalid={Boolean(errors.email)}
                        aria-describedby={errors.email ? "contact-email-error" : undefined}
                        className={`${fieldBaseClasses} ${
                          errors.email
                            ? "border-[#E11D48] bg-rose-50/60 focus:border-[#E11D48] focus:ring-[#E11D48]/15"
                            : "border-slate-200/95 hover:border-slate-300"
                        }`}
                      />
                      {errors.email && (
                        <p
                          id="contact-email-error"
                          className="mt-1.5 flex items-center gap-1.5 text-xs font-medium text-[#BE123C]"
                        >
                          <AlertCircle size={13} className="shrink-0" aria-hidden="true" />
                          <span>{errors.email}</span>
                        </p>
                      )}
                    </div>
                  </div>

                  {/* Message */}
                  <div>
                    <div className="mb-1.5 flex items-baseline justify-between gap-2">
                      <label
                        htmlFor="contact-message"
                        className="text-[13px] font-semibold text-slate-700"
                      >
                        Message
                        <span aria-hidden="true" className="ml-0.5 text-[#E11D48]">
                          *
                        </span>
                      </label>
                      <span
                        id="contact-message-hint"
                        className="font-mono text-[11px] tabular-nums text-slate-400"
                      >
                        {messageLength > 0 ? `${messageLength} / 2,000` : "10–2,000 chars"}
                      </span>
                    </div>
                    <textarea
                      ref={messageRef}
                      id="contact-message"
                      name="message"
                      required
                      minLength={10}
                      maxLength={2000}
                      rows={5}
                      placeholder="Tell me what you're working on, what broke, or what you'd like to see in NotchVault…"
                      value={formData.message}
                      onChange={(e) => handleChange("message", e.target.value)}
                      onBlur={() => handleBlur("message")}
                      aria-invalid={Boolean(errors.message)}
                      aria-describedby={
                        errors.message
                          ? "contact-message-hint contact-message-error"
                          : "contact-message-hint"
                      }
                      className={`${fieldBaseClasses} min-h-[132px] resize-y leading-relaxed ${
                        errors.message
                          ? "border-[#E11D48] bg-rose-50/60 focus:border-[#E11D48] focus:ring-[#E11D48]/15"
                          : "border-slate-200/95 hover:border-slate-300"
                      }`}
                    />
                    {errors.message && (
                      <p
                        id="contact-message-error"
                        className="mt-1.5 flex items-center gap-1.5 text-xs font-medium text-[#BE123C]"
                      >
                        <AlertCircle size={13} className="shrink-0" aria-hidden="true" />
                        <span>{errors.message}</span>
                      </p>
                    )}
                  </div>

                  {status === "error" && (
                    <div
                      role="alert"
                      className="flex items-start gap-2 rounded-xl border border-[#F43F5E]/30 bg-rose-50 px-3.5 py-2.5 text-xs font-medium text-[#BE123C]"
                    >
                      <AlertCircle size={15} className="mt-0.5 shrink-0" aria-hidden="true" />
                      <span>{errorMessage}</span>
                    </div>
                  )}

                  <div className="pt-1">
                    <button
                      type="submit"
                      disabled={status === "submitting"}
                      className="inline-flex h-12 w-full items-center justify-center gap-2 rounded-full bg-[#2563EB] px-6 text-sm font-semibold text-white shadow-[0_10px_28px_-8px_rgba(37,99,235,0.55)] transition-all hover:-translate-y-0.5 hover:bg-[#1D4ED8] disabled:pointer-events-none disabled:opacity-60"
                    >
                      {status === "submitting" ? (
                        <span>Sending…</span>
                      ) : (
                        <>
                          <Send size={15} aria-hidden="true" />
                          <span>Send Message</span>
                        </>
                      )}
                    </button>
                  </div>
                </form>
              )}
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
