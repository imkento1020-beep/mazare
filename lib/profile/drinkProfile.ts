export type DrinkingStrength = 1 | 2 | 3 | 4 | 5;

export const DRINKING_STRENGTH_OPTIONS: {
  value: DrinkingStrength;
  label: string;
  hint: string;
}[] = [
  { value: 1, label: "ほぼ飲めない", hint: "浅め・ソフトドリンク中心" },
  { value: 2, label: "軽め", hint: "ビール1杯で十分" },
  { value: 3, label: "ふつう", hint: "2〜3杯くらい" },
  { value: 4, label: "強め", hint: "最後まで楽しめる" },
  { value: 5, label: "かなり強い", hint: "〆まで余裕" },
];

export type GuestDrinkProfile = {
  favoriteDrink: string | null;
  drinkingStrength: DrinkingStrength | null;
  favoriteDrinkAreas: string | null;
};

export function normalizeDrinkingStrength(raw: unknown): DrinkingStrength | null {
  const n = typeof raw === "number" ? raw : Number(raw);
  if (!Number.isFinite(n)) return null;
  const v = Math.round(n);
  if (v < 1 || v > 5) return null;
  return v as DrinkingStrength;
}

export function normalizeFavoriteDrink(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const trimmed = raw.trim().slice(0, 40);
  return trimmed || null;
}

export function normalizeFavoriteDrinkAreas(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const trimmed = raw.trim().slice(0, 120);
  return trimmed || null;
}

export function labelForDrinkingStrength(
  strength: DrinkingStrength | null | undefined,
): string | null {
  if (strength == null) return null;
  return DRINKING_STRENGTH_OPTIONS.find((o) => o.value === strength)?.label ?? null;
}