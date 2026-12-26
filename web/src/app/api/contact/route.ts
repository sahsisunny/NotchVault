import { NextResponse } from "next/server";
import { z } from "zod";
import { Resend } from "resend";

const ContactSchema = z.object({
  name: z
    .string()
    .trim()
    .min(2, "Name must be at least 2 characters")
    .max(100, "Name must be 100 characters or fewer"),
  email: z.string().trim().email("Please provide a valid email address").max(254),
  message: z
    .string()
    .trim()
    .min(10, "Message must be at least 10 characters")
    .max(2000, "Message must be 2,000 characters or fewer"),
  honeypot: z.string().optional(),
});

const RATE_LIMIT_WINDOW_MS = 10 * 60 * 1000;
const RATE_LIMIT_MAX_REQUESTS = 5;
const rateBuckets = new Map<string, number[]>();

function escapeHtml(str: string): string {
  return str
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#039;");
}

function getClientIp(req: Request): string {
  const forwarded = req.headers.get("x-forwarded-for");
  if (forwarded) return forwarded.split(",")[0]?.trim() || "unknown";
  return req.headers.get("x-nf-client-connection-ip") || "unknown";
}

function isRateLimited(ip: string): boolean {
  const now = Date.now();
  const recent = (rateBuckets.get(ip) ?? []).filter(
    (ts) => now - ts < RATE_LIMIT_WINDOW_MS
  );
  if (recent.length >= RATE_LIMIT_MAX_REQUESTS) {
    rateBuckets.set(ip, recent);
    return true;
  }
  recent.push(now);
  rateBuckets.set(ip, recent);
  if (rateBuckets.size > 500) {
    for (const [key, timestamps] of rateBuckets) {
      if (timestamps.every((ts) => now - ts >= RATE_LIMIT_WINDOW_MS)) {
        rateBuckets.delete(key);
      }
    }
  }
  return false;
}

export async function POST(req: Request) {
  try {
    const contentType = req.headers.get("content-type") ?? "";
    if (!contentType.includes("application/json")) {
      return NextResponse.json(
        { error: "Expected a JSON request body." },
        { status: 415 }
      );
    }

    const body = await req.json().catch(() => null);
    if (!body || typeof body !== "object") {
      return NextResponse.json({ error: "Invalid request payload." }, { status: 400 });
    }

    // Honeypot anti-spam check (run before schema validation so bots are silently accepted)
    const rawHoneypot = (body as { honeypot?: unknown }).honeypot;
    if (typeof rawHoneypot === "string" && rawHoneypot.trim().length > 0) {
      return NextResponse.json({ success: true });
    }

    const result = ContactSchema.safeParse(body);
    if (!result.success) {
      const issue = result.error.issues[0];
      const fieldName = issue?.path[0];
      const field =
        fieldName === "name" || fieldName === "email" || fieldName === "message"
          ? fieldName
          : undefined;
      return NextResponse.json(
        { error: issue?.message || "Invalid input", field },
        { status: 400 }
      );
    }

    if (isRateLimited(getClientIp(req))) {
      return NextResponse.json(
        { error: "Too many messages sent recently. Please try again in a few minutes." },
        { status: 429 }
      );
    }

    const { name, email, message } = result.data;
    const resendApiKey = process.env.RESEND_API_KEY;
    const toEmail = process.env.CONTACT_TO_EMAIL || "sahsisunny@gmail.com";
    const fromEmail =
      process.env.CONTACT_FROM_EMAIL || "NotchVault Contact <onboarding@resend.dev>";

    if (!resendApiKey) {
      console.warn(
        `[NotchVault Contact] RESEND_API_KEY is not set; cannot deliver message from ${name} <${email}>.`
      );
      return NextResponse.json(
        {
          error: `Email delivery isn't configured yet. Please email ${toEmail} directly.`,
        },
        { status: 503 }
      );
    }

    const resend = new Resend(resendApiKey);
    const { error } = await resend.emails.send({
      from: fromEmail,
      to: toEmail,
      replyTo: email,
      subject: `New Message from ${name} [NotchVault]`,
      text: `Name: ${name}\nEmail: ${email}\n\nMessage:\n${message}`,
      html: `
        <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; max-width: 600px; margin: 0 auto; padding: 24px; border: 1px solid #e2e8f0; border-radius: 8px;">
          <h2 style="color: #0f172a; margin-top: 0; font-size: 20px;">New NotchVault Contact Message</h2>
          <div style="background-color: #f8fafc; padding: 16px; border-radius: 6px; margin: 16px 0; border: 1px solid #e2e8f0;">
            <p style="margin: 0 0 8px 0; font-size: 14px; color: #334155;"><strong>From:</strong> ${escapeHtml(name)}</p>
            <p style="margin: 0; font-size: 14px; color: #334155;"><strong>Email:</strong> <a href="mailto:${escapeHtml(email)}" style="color: #2563eb; text-decoration: none;">${escapeHtml(email)}</a></p>
          </div>
          <h3 style="color: #334155; margin-bottom: 8px; font-size: 15px;">Message:</h3>
          <div style="white-space: pre-wrap; background: #ffffff; padding: 16px; border: 1px solid #e2e8f0; border-radius: 6px; color: #1e293b; font-size: 14px; line-height: 1.6;">${escapeHtml(message)}</div>
          <p style="margin-top: 24px; font-size: 12px; color: #64748b; border-top: 1px solid #e2e8f0; padding-top: 12px;">
            Sent from <a href="https://notchvault.sunnysahsi.com" style="color: #2563eb;">notchvault.sunnysahsi.com</a> contact form. Hit <strong>Reply</strong> to respond directly to ${escapeHtml(name)}.
          </p>
        </div>
      `,
    });

    if (error) {
      console.error("[Resend API Error]:", error);
      return NextResponse.json(
        { error: `Failed to send email. Please try again or email ${toEmail} directly.` },
        { status: 500 }
      );
    }

    return NextResponse.json({
      success: true,
      message: "Thank you! Your message has been sent.",
    });
  } catch (error) {
    console.error("Contact API error:", error);
    return NextResponse.json(
      { error: "Internal server error. Please try again later." },
      { status: 500 }
    );
  }
}
