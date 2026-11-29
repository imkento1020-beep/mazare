type ProfileDrinkSummaryProps = {
  favoriteDrink: string | null;
  drinkingStrengthLabel: string | null;
  favoriteDrinkAreas: string | null;
};

export default function ProfileDrinkSummary({
  favoriteDrink,
  drinkingStrengthLabel,
  favoriteDrinkAreas,
}: ProfileDrinkSummaryProps) {
  if (!favoriteDrink && !drinkingStrengthLabel && !favoriteDrinkAreas) {
    return (
      <p className="text-sm text-[#9994a8]">まだ飲みプロフィールは未設定です。</p>
    );
  }

  return (
    <dl className="space-y-3 text-sm">
      {favoriteDrink ? (
        <div>
          <dt className="text-xs font-bold text-[#9994a8]">好きなお酒</dt>
          <dd className="mt-1 font-bold text-[#eeeaf4]">{favoriteDrink}</dd>
        </div>
      ) : null}
      {drinkingStrengthLabel ? (
        <div>
          <dt className="text-xs font-bold text-[#9994a8]">飲みのペース</dt>
          <dd className="mt-1 font-bold text-[#eeeaf4]">
            {drinkingStrengthLabel}
          </dd>
        </div>
      ) : null}
      {favoriteDrinkAreas ? (
        <div>
          <dt className="text-xs font-bold text-[#9994a8]">
            よく飲みに行くエリア
          </dt>
          <dd className="mt-1 leading-relaxed text-[#eeeaf4]">
            {favoriteDrinkAreas}
          </dd>
        </div>
      ) : null}
    </dl>
  );
}