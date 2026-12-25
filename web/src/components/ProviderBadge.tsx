import React from "react";
import { Lock, Shield, Sparkles, Terminal, Zap, KeyRound, Database, Cloud, Flame, Hash, MessageSquare, Phone, Infinity as InfinityIcon, Code2, Box, ShoppingBag, Leaf, Cpu, Triangle } from "lucide-react";
import { detectVaultBrand, type VaultBrandDef } from "@/lib/data";

interface ProviderBadgeProps {
  brand?: VaultBrandDef;
  query?: string;
  size?: number;
  className?: string;
}

export function ProviderBadge({
  brand: providedBrand,
  query,
  size = 40,
  className = "",
}: ProviderBadgeProps) {
  const brand = providedBrand ?? detectVaultBrand(query ?? "");
  const radius = Math.round(size * 0.25);
  const iconSize = Math.round(size * 0.44);

  const renderGlyph = () => {
    switch (brand.name) {
      case "Vercel":
        return <Triangle size={iconSize} fill={brand.fg} stroke={brand.fg} aria-hidden="true" />;
      case "GitHub":
        return <Code2 size={iconSize} strokeWidth={2.2} aria-hidden="true" />;
      case "Docker":
        return <Box size={iconSize} strokeWidth={2.1} aria-hidden="true" />;
      case "Supabase":
        return <Zap size={iconSize} fill={brand.fg} strokeWidth={1.6} aria-hidden="true" />;
      case "Google":
        return <Sparkles size={iconSize} strokeWidth={2.1} aria-hidden="true" />;
      case "Firebase":
        return <Flame size={iconSize} fill={brand.fg} strokeWidth={1.4} aria-hidden="true" />;
      case "Cloudflare":
      case "Azure":
        return <Cloud size={iconSize} fill={brand.fg} strokeWidth={1.4} aria-hidden="true" />;
      case "Postgres":
        return <Database size={iconSize} strokeWidth={2.1} aria-hidden="true" />;
      case "MongoDB":
        return <Leaf size={iconSize} fill={brand.fg} strokeWidth={1.5} aria-hidden="true" />;
      case "Redis":
        return <Cpu size={iconSize} strokeWidth={2.1} aria-hidden="true" />;
      case "Slack":
        return <Hash size={iconSize} strokeWidth={2.4} aria-hidden="true" />;
      case "Discord":
        return <MessageSquare size={iconSize} fill={brand.fg} strokeWidth={1.2} aria-hidden="true" />;
      case "Twilio":
        return <Phone size={iconSize} fill={brand.fg} strokeWidth={1.2} aria-hidden="true" />;
      case "Shopify":
        return <ShoppingBag size={iconSize} strokeWidth={2.1} aria-hidden="true" />;
      case "SSH Key":
        return <KeyRound size={iconSize} strokeWidth={2.1} aria-hidden="true" />;
      case "Password":
        return <Lock size={iconSize} strokeWidth={2.2} aria-hidden="true" />;
      case "Vault":
        return <Shield size={iconSize} strokeWidth={2.2} aria-hidden="true" />;
      case "OpenAI":
        return <Sparkles size={iconSize} strokeWidth={2.3} aria-hidden="true" />;
      case "Meta":
        return <InfinityIcon size={iconSize} strokeWidth={2.2} aria-hidden="true" />;
      case "Terminal":
        return <Terminal size={iconSize} strokeWidth={2.2} aria-hidden="true" />;
      default: {
        const fontSize =
          brand.mark.length >= 3
            ? Math.round(size * 0.27)
            : brand.mark.length === 2
              ? Math.round(size * 0.34)
              : Math.round(size * 0.44);
        return (
          <span
            style={{ fontSize, lineHeight: 1 }}
            className={
              brand.name === "Anthropic"
                ? "font-serif font-black tracking-tighter"
                : brand.name === "Stripe"
                  ? "font-sans font-black italic"
                  : "font-sans font-extrabold tracking-tight"
            }
          >
            {brand.mark}
          </span>
        );
      }
    }
  };

  return (
    <span
      title={brand.name}
      style={{
        width: size,
        height: size,
        borderRadius: radius,
        background: `linear-gradient(180deg, ${brand.bg}ee 0%, ${brand.bg} 100%)`,
        color: brand.fg,
        boxShadow: `0 6px 16px -6px ${brand.bg}88, inset 0 1px 0 rgba(255,255,255,0.28)`,
      }}
      className={`inline-flex shrink-0 items-center justify-center border border-white/20 select-none ${className}`}
    >
      {renderGlyph()}
    </span>
  );
}
