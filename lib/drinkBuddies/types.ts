export type PostAudience = "network" | "buddies";

export type DrinkBuddyStatus = "pending" | "accepted" | "declined";

export type DrinkBuddyLink = {
  user_a: string;
  user_b: string;
  requested_by: string;
  status: DrinkBuddyStatus;
  created_at: string;
  responded_at: string | null;
  buddy_id: string;
  buddy_display_name: string | null;
  buddy_profile_image: string | null;
};