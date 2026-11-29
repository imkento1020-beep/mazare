import type { PostAudience } from "@/lib/drinkBuddies/types";

export const POST_AUDIENCE_LABELS: Record<
  PostAudience,
  { title: string; subtitle: string }
> = {
  network: {
    title: "みんなに公開",
    subtitle: "ネットワーク全体に表示（新しい人とつながりたいとき）",
  },
  buddies: {
    title: "飲み友だけ",
    subtitle: "承認した飲み友だけに表示（身内向け）",
  },
};