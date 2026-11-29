"use client";

import {
  FeedCommentIcon,
  FeedPeopleIcon,
} from "@/components/icons/FeedActionIcons";
import { hasMazaruSelection, type PostMazaruSettings } from "@/lib/guest-post/mazaruSettings";
import { MazaranaiIcon, MazaruIcon } from "@/components/icons/MazaruModeIcons";

type ToolId = "comment" | "mood" | "party" | "audience";

type PostFinishToolRailProps = {
  activeSheet: ToolId | null;
  onOpen: (id: ToolId) => void;
  mazaruSettings: PostMazaruSettings;
  partySize: number | null;
  hasComment: boolean;
  audience: "network" | "buddies";
};

function RailButton({
  label,
  active,
  onClick,
  children,
}: {
  label: string;
  active?: boolean;
  onClick: () => void;
  children: React.ReactNode;
}) {
  return (
    <button
      type="button"
      onClick={onClick}
      aria-label={label}
      className={`flex h-11 w-11 items-center justify-center rounded-full border shadow-lg backdrop-blur-md transition ${
        active
          ? "border-[#ff3d00]/60 bg-[#ff3d00]/25"
          : "border-white/15 bg-black/45 hover:bg-black/60"
      }`}
    >
      {children}
    </button>
  );
}

export default function PostFinishToolRail({
  activeSheet,
  onOpen,
  mazaruSettings,
  partySize,
  hasComment,
  audience,
}: PostFinishToolRailProps) {
  return (
    <div className="absolute right-3 top-1/2 z-20 flex -translate-y-1/2 flex-col items-center gap-3 pb-[env(safe-area-inset-bottom,0px)]">
      <RailButton
        label="コメントとタグ"
        active={activeSheet === "comment" || hasComment}
        onClick={() => onOpen("comment")}
      >
        <FeedCommentIcon size={20} color="#ffffff" />
      </RailButton>

      <RailButton
        label="今夜マザる？"
        active={activeSheet === "mood" || hasMazaruSelection(mazaruSettings)}
        onClick={() => onOpen("mood")}
      >
        {mazaruSettings.mode === "mazaru" ? (
          <span className="text-[#00e87a]">
            <MazaruIcon size={22} />
          </span>
        ) : mazaruSettings.mode === "mazaranai" ? (
          <span className="text-[#c4bfd6]">
            <MazaranaiIcon size={22} />
          </span>
        ) : (
          <span className="text-[10px] font-black text-white">?</span>
        )}
      </RailButton>

      <RailButton
        label="公開範囲"
        active={activeSheet === "audience" || audience === "buddies"}
        onClick={() => onOpen("audience")}
      >
        <span
          className={`text-[10px] font-black ${audience === "buddies" ? "text-[#00e87a]" : "text-white"}`}
        >
          {audience === "buddies" ? "友" : "全"}
        </span>
      </RailButton>

      <RailButton
        label="誰といる？"
        active={activeSheet === "party" || partySize != null}
        onClick={() => onOpen("party")}
      >
        {partySize != null && partySize >= 1 ? (
          <span className="text-sm font-black tabular-nums text-white">
            {partySize}
          </span>
        ) : (
          <FeedPeopleIcon size={20} color="#00e87a" />
        )}
      </RailButton>
    </div>
  );
}

export type { ToolId };
