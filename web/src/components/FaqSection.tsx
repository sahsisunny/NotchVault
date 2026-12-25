"use client";

import { useState } from "react";
import { Plus } from "lucide-react";
import { FAQ_ITEMS } from "@/lib/data";

export function FaqSection() {
  const [openIndex, setOpenIndex] = useState<number | null>(0);

  return (
    <section
      aria-labelledby="faq-heading"
      className="bg-white px-4 py-16 sm:px-6 lg:px-8 lg:py-20"
    >
      <div className="mx-auto max-w-3xl">
        <h2
          id="faq-heading"
          className="mb-8 text-center text-2xl font-extrabold tracking-[-0.03em] text-slate-900 sm:text-3xl"
        >
          Quick answers
        </h2>

        <div className="space-y-2.5">
          {FAQ_ITEMS.map((item, idx) => {
            const isOpen = openIndex === idx;
            const triggerId = `faq-trigger-${idx}`;
            const panelId = `faq-panel-${idx}`;

            return (
              <div
                key={item.q}
                data-open={isOpen ? "true" : "false"}
                className={`nv-accordion-item rounded-2xl border transition-all duration-300 ${
                  isOpen
                    ? "border-[#2563EB]/35 bg-white shadow-[0_12px_30px_-18px_rgba(37,99,235,0.32)]"
                    : "border-slate-200/90 bg-[#F8FAFE] hover:border-slate-300"
                }`}
              >
                <h3>
                  <button
                    id={triggerId}
                    type="button"
                    aria-expanded={isOpen}
                    aria-controls={panelId}
                    onClick={() => setOpenIndex((cur) => (cur === idx ? null : idx))}
                    className="flex w-full items-center justify-between gap-4 px-5 py-4 text-left text-sm font-semibold text-slate-900 sm:text-[15px]"
                  >
                    <span>{item.q}</span>
                    <span
                      aria-hidden="true"
                      className={`nv-accordion-icon inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-full transition-colors duration-250 ${
                        isOpen
                          ? "bg-[#2563EB] text-white"
                          : "bg-slate-200/75 text-slate-600"
                      }`}
                    >
                      <Plus size={15} strokeWidth={2.5} />
                    </span>
                  </button>
                </h3>

                <div
                  id={panelId}
                  role="region"
                  aria-labelledby={triggerId}
                  data-open={isOpen ? "true" : "false"}
                  aria-hidden={!isOpen}
                  className="nv-accordion-panel"
                >
                  <div className="nv-accordion-inner">
                    <p className="px-5 pb-5 text-sm leading-relaxed text-slate-600">
                      {item.a}
                    </p>
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      </div>
    </section>
  );
}
