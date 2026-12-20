"use client";

import { useId, useState } from "react";
import { ChevronDown } from "lucide-react";

export interface FaqItem {
  q: string;
  a: string;
}

export function FaqAccordion({ items }: { items: FaqItem[] }) {
  const baseId = useId();
  const [openIndices, setOpenIndices] = useState<number[]>([0]);

  const toggleIndex = (idx: number) => {
    setOpenIndices((prev) =>
      prev.includes(idx) ? prev.filter((item) => item !== idx) : [...prev, idx]
    );
  };

  return (
    <div className="faq-accordion">
      {items.map((item, idx) => {
        const isOpen = openIndices.includes(idx);
        const triggerId = `${baseId}-faq-trigger-${idx}`;
        const panelId = `${baseId}-faq-panel-${idx}`;

        return (
          <div key={item.q} className="faq-row">
            <h3>
              <button
                id={triggerId}
                type="button"
                aria-expanded={isOpen}
                aria-controls={panelId}
                className="faq-trigger"
                onClick={() => toggleIndex(idx)}
              >
                <span>{item.q}</span>
                <ChevronDown
                  size={17}
                  aria-hidden="true"
                  className={`faq-chevron ${isOpen ? "open" : ""}`}
                />
              </button>
            </h3>
            <div
              id={panelId}
              role="region"
              aria-labelledby={triggerId}
              aria-hidden={!isOpen}
              className={`faq-panel ${isOpen ? "open" : ""}`}
            >
              <div className="faq-panel-inner">
                <p>{item.a}</p>
              </div>
            </div>
          </div>
        );
      })}
    </div>
  );
}
