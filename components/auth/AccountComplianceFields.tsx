import Link from "next/link";

type AccountComplianceFieldsProps = {
  ageConfirmed: boolean;
  termsAccepted: boolean;
  onAgeConfirmedChange: (value: boolean) => void;
  onTermsAcceptedChange: (value: boolean) => void;
  idPrefix?: string;
};

export default function AccountComplianceFields({
  ageConfirmed,
  termsAccepted,
  onAgeConfirmedChange,
  onTermsAcceptedChange,
  idPrefix = "compliance",
}: AccountComplianceFieldsProps) {
  return (
    <div className="space-y-3 rounded-xl border border-white/10 bg-[#111118] p-4">
      <label
        htmlFor={`${idPrefix}-age`}
        className="flex cursor-pointer items-start gap-3 text-sm text-[#eeeaf4]"
      >
        <input
          id={`${idPrefix}-age`}
          type="checkbox"
          checked={ageConfirmed}
          onChange={(e) => onAgeConfirmedChange(e.target.checked)}
          className="mt-0.5 h-4 w-4 shrink-0 rounded border-white/20 bg-[#080810] text-[#ff3d00] focus:ring-[#ff3d00]/40"
        />
        <span>私は20歳以上です</span>
      </label>
      <label
        htmlFor={`${idPrefix}-terms`}
        className="flex cursor-pointer items-start gap-3 text-sm text-[#eeeaf4]"
      >
        <input
          id={`${idPrefix}-terms`}
          type="checkbox"
          checked={termsAccepted}
          onChange={(e) => onTermsAcceptedChange(e.target.checked)}
          className="mt-0.5 h-4 w-4 shrink-0 rounded border-white/20 bg-[#080810] text-[#ff3d00] focus:ring-[#ff3d00]/40"
        />
        <span>
          <Link
            href="/terms"
            className="font-semibold text-[#ff3d00] hover:text-[#e63600]"
            target="_blank"
            rel="noopener noreferrer"
          >
            利用規約
          </Link>
          と
          <Link
            href="/privacy"
            className="font-semibold text-[#ff3d00] hover:text-[#e63600]"
            target="_blank"
            rel="noopener noreferrer"
          >
            プライバシーポリシー
          </Link>
          に同意します
        </span>
      </label>
    </div>
  );
}

export function accountComplianceFormValid(
  ageConfirmed: boolean,
  termsAccepted: boolean,
): boolean {
  return ageConfirmed && termsAccepted;
}