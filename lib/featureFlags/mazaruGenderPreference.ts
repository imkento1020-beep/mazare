/** マザる「求める人数（男女）」の表示・入力・検索。未設定時はオン。 */
export function isMazaruGenderPreferenceEnabled(): boolean {
  const raw =
    process.env.NEXT_PUBLIC_FEATURE_MAZARU_GENDER_PREFERENCE ?? "";
  const trimmed = raw.trim().toLowerCase();
  if (!trimmed) return true;
  return trimmed !== "false" && trimmed !== "0";
}