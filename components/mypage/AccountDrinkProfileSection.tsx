"use client";

import { useCallback, useEffect, useState } from "react";
import {
  DRINKING_STRENGTH_OPTIONS,
  type DrinkingStrength,
} from "@/lib/profile/drinkProfile";
import {
  fetchGuestDrinkProfile,
  updateGuestDrinkProfile,
} from "@/lib/mypage/drinkProfileApi";

type AccountDrinkProfileSectionProps = {
  userId: string;
};

export default function AccountDrinkProfileSection({
  userId,
}: AccountDrinkProfileSectionProps) {
  const [favoriteDrink, setFavoriteDrink] = useState("");
  const [drinkingStrength, setDrinkingStrength] =
    useState<DrinkingStrength | null>(null);
  const [favoriteAreas, setFavoriteAreas] = useState("");
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [saved, setSaved] = useState(false);
  const [migrationRequired, setMigrationRequired] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    const result = await fetchGuestDrinkProfile(userId);
    setMigrationRequired(result.migrationRequired);
    if (result.error) setError(result.error);
    setFavoriteDrink(result.data.favoriteDrink ?? "");
    setDrinkingStrength(result.data.drinkingStrength);
    setFavoriteAreas(result.data.favoriteDrinkAreas ?? "");
    setLoading(false);
  }, [userId]);

  useEffect(() => {
    void load();
  }, [load]);

  async function handleSave() {
    setSaving(true);
    setError(null);
    setSaved(false);
    const result = await updateGuestDrinkProfile({
      userId,
      favoriteDrink,
      drinkingStrength,
      favoriteDrinkAreas: favoriteAreas,
    });
    setSaving(false);
    if (result.migrationRequired) setMigrationRequired(true);
    if (result.error) {
      setError(result.error);
      return;
    }
    setSaved(true);
    window.setTimeout(() => setSaved(false), 2500);
  }

  return (
    <section className="space-y-4 rounded-2xl border border-white/[0.07] bg-[#111118] p-4">
      <div>
        <h2 className="text-sm font-black text-[#eeeaf4]">飲みプロフィール</h2>
        <p className="mt-1 text-xs text-[#9994a8]">
          つながりやすさの参考に。公開プロフィールにも反映できます。
        </p>
      </div>

      {migrationRequired ? (
        <p className="rounded-lg border border-amber-500/30 bg-amber-500/10 px-3 py-2 text-xs text-amber-200">
          データベースに列がありません。管理者が{" "}
          <code className="text-[10px]">supabase/profile-drink-prefs.sql</code>{" "}
          を実行すると保存できます。
        </p>
      ) : null}

      {loading ? (
        <p className="text-xs text-[#9994a8]">読み込み中…</p>
      ) : (
        <div className="space-y-4">
          <label className="block">
            <span className="text-xs font-bold text-[#9994a8]">
              好きなお酒
            </span>
            <input
              type="text"
              value={favoriteDrink}
              onChange={(e) => setFavoriteDrink(e.target.value)}
              maxLength={40}
              placeholder="例: ハイボール、ニューヨーク"
              className="mt-2 w-full rounded-xl border border-white/10 bg-[#080810] px-3 py-2.5 text-sm text-[#eeeaf4] outline-none focus:border-[#ff3d00]/40"
            />
          </label>

          <div>
            <span className="text-xs font-bold text-[#9994a8]">飲みの強さ</span>
            <p className="mt-1 text-[11px] leading-relaxed text-[#9994a8]">
              マザったときのペース感の目安です（お酒の種類や体調とは別）。
            </p>
            <div className="mt-2 space-y-2">
              {DRINKING_STRENGTH_OPTIONS.map((option) => {
                const active = drinkingStrength === option.value;
                return (
                  <button
                    key={option.value}
                    type="button"
                    onClick={() =>
                      setDrinkingStrength(
                        active ? null : option.value,
                      )
                    }
                    className={`flex w-full flex-col items-start rounded-xl border px-3 py-2.5 text-left transition ${
                      active
                        ? "border-[#00e87a]/50 bg-[#00e87a]/10"
                        : "border-white/10 bg-[#0d0d12]"
                    }`}
                  >
                    <span
                      className={`text-sm font-bold ${active ? "text-[#00e87a]" : "text-[#eeeaf4]"}`}
                    >
                      {option.value}. {option.label}
                    </span>
                    <span className="mt-0.5 text-[11px] text-[#9994a8]">
                      {option.hint}
                    </span>
                  </button>
                );
              })}
            </div>
          </div>

          <label className="block">
            <span className="text-xs font-bold text-[#9994a8]">
              よく飲みに行くエリア
            </span>
            <textarea
              value={favoriteAreas}
              onChange={(e) => setFavoriteAreas(e.target.value)}
              maxLength={120}
              rows={3}
              placeholder="例: 渋谷・代官山、横浜関内"
              className="mt-2 w-full resize-none rounded-xl border border-white/10 bg-[#080810] px-3 py-2.5 text-sm leading-relaxed text-[#eeeaf4] outline-none focus:border-[#ff3d00]/40"
            />
          </label>

          <button
            type="button"
            disabled={saving || migrationRequired}
            onClick={() => void handleSave()}
            className="w-full rounded-xl bg-[#ff3d00] py-3 text-sm font-black text-white disabled:opacity-50"
          >
            {saving ? "保存中…" : "飲みプロフィールを保存"}
          </button>

          {saved ? (
            <p className="text-center text-xs font-bold text-[#00e87a]">
              保存しました
            </p>
          ) : null}
          {error ? (
            <p className="text-xs text-red-400">{error}</p>
          ) : null}
        </div>
      )}
    </section>
  );
}