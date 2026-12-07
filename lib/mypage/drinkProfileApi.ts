import { supabase } from "@/lib/supabase";
import { userFacingMessage } from "@/lib/errors/userFacing";
import {
  normalizeDrinkingStrength,
  normalizeFavoriteDrink,
  normalizeFavoriteDrinkAreas,
  type DrinkingStrength,
  type GuestDrinkProfile,
} from "@/lib/profile/drinkProfile";

const SELECT_DRINK_PROFILE =
  "favorite_drink, drinking_strength, favorite_drink_areas";

export async function fetchGuestDrinkProfile(userId: string): Promise<{
  data: GuestDrinkProfile;
  error: string | null;
  migrationRequired: boolean;
}> {
  const empty: GuestDrinkProfile = {
    favoriteDrink: null,
    drinkingStrength: null,
    favoriteDrinkAreas: null,
  };

  const { data, error } = await supabase
    .from("profiles")
    .select(SELECT_DRINK_PROFILE)
    .eq("id", userId)
    .maybeSingle();

  if (error?.message.includes("favorite_drink")) {
    return { data: empty, error: null, migrationRequired: true };
  }
  if (error) return { data: empty, error: userFacingMessage(error, "load"), migrationRequired: false };

  return {
    data: {
      favoriteDrink: normalizeFavoriteDrink(data?.favorite_drink),
      drinkingStrength: normalizeDrinkingStrength(data?.drinking_strength),
      favoriteDrinkAreas: normalizeFavoriteDrinkAreas(data?.favorite_drink_areas),
    },
    error: null,
    migrationRequired: false,
  };
}

export async function updateGuestDrinkProfile(input: {
  userId: string;
  favoriteDrink: string;
  drinkingStrength: DrinkingStrength | null;
  favoriteDrinkAreas: string;
}): Promise<{ error: string | null; migrationRequired: boolean }> {
  const row = {
    favorite_drink: normalizeFavoriteDrink(input.favoriteDrink),
    drinking_strength: input.drinkingStrength,
    favorite_drink_areas: normalizeFavoriteDrinkAreas(input.favoriteDrinkAreas),
  };

  const { error } = await supabase
    .from("profiles")
    .update(row)
    .eq("id", input.userId);

  if (error?.message.includes("favorite_drink")) {
    return {
      error:
        "飲みプロフィールの保存に新しい列が必要です。Supabase で supabase/profile-drink-prefs.sql を実行してください。",
      migrationRequired: true,
    };
  }

  if (error) return { error: userFacingMessage(error, "load"), migrationRequired: false };
  return { error: null, migrationRequired: false };
}