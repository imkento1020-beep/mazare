"use client";

import type { PostAudience } from "@/lib/drinkBuddies/types";
import { POST_AUDIENCE_LABELS } from "@/lib/drinkBuddies/constants";

type PostAudiencePickerProps = {
  value: PostAudience;
  onChange: (value: PostAudience) => void;
};

export default function PostAudiencePicker({
  value,
  onChange,
}: PostAudiencePickerProps) {
  return (
    <div className="space-y-2">
      <p className="text-xs leading-relaxed text-[#9994a8]">
        知らない人とつながりたいときは「みんなに公開」、身内だけに見せたいときは「飲み友だけ」を選んでください。
      </p>
      {(["network", "buddies"] as const).map((key) => {
        const item = POST_AUDIENCE_LABELS[key];
        const active = value === key;
        return (
          <button
            key={key}
            type="button"
            onClick={() => onChange(key)}
            className={`w-full rounded-xl border px-3 py-3 text-left transition ${
              active
                ? "border-[#00e87a]/50 bg-[#00e87a]/10"
                : "border-white/10 bg-[#111118]"
            }`}
          >
            <p
              className={`text-sm font-bold ${active ? "text-[#00e87a]" : "text-[#eeeaf4]"}`}
            >
              {item.title}
            </p>
            <p className="mt-1 text-[11px] leading-relaxed text-[#9994a8]">
              {item.subtitle}
            </p>
          </button>
        );
      })}
    </div>
  );
}