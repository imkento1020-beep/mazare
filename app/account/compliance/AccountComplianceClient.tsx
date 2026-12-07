"use client";

import { useEffect, useState } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import AuthLayout from "@/components/auth/AuthLayout";
import AuthScreenTopBar from "@/components/auth/AuthScreenTopBar";
import AccountComplianceFields, {
  accountComplianceFormValid,
} from "@/components/auth/AccountComplianceFields";
import { supabase } from "@/lib/supabase";
import { isRegisteredUser } from "@/lib/auth/anonymous";
import { getLoginPathWithReturn } from "@/lib/auth/authPaths";
import { getSafeRedirectPath } from "@/lib/auth/safeRedirectPath";
import {
  fetchAccountCompliance,
  recordAccountCompliance,
} from "@/lib/auth/accountCompliance";
import { useNativeApp } from "@/hooks/useNativeApp";
import { userFacingMessage } from "@/lib/errors/userFacing";

export default function AccountComplianceClient() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const { isNative } = useNativeApp();
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [ageConfirmed, setAgeConfirmed] = useState(false);
  const [termsAccepted, setTermsAccepted] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const nextPath = getSafeRedirectPath(searchParams.get("next"));

  useEffect(() => {
    void (async () => {
      const {
        data: { session },
      } = await supabase.auth.getSession();

      if (!isRegisteredUser(session?.user)) {
        router.replace(getLoginPathWithReturn("/account/compliance"));
        return;
      }

      const { compliant } = await fetchAccountCompliance(session!.user!.id);
      if (compliant) {
        router.replace(nextPath);
        return;
      }

      setLoading(false);
    })();
  }, [router, nextPath]);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!accountComplianceFormValid(ageConfirmed, termsAccepted)) {
      setError("20歳以上の確認と規約への同意が必要です。");
      return;
    }

    setSubmitting(true);
    setError(null);

    const {
      data: { session },
    } = await supabase.auth.getSession();
    const userId = session?.user?.id;
    if (!userId) {
      setSubmitting(false);
      router.replace(getLoginPathWithReturn("/account/compliance"));
      return;
    }

    const { error: saveError } = await recordAccountCompliance(userId);
    setSubmitting(false);

    if (saveError) {
      setError(userFacingMessage(saveError, "save"));
      return;
    }

    router.replace(nextPath);
  }

  if (loading) {
    return (
      <AuthLayout>
        <div className="flex min-h-[40vh] items-center justify-center">
          <div className="h-8 w-8 animate-spin rounded-full border-2 border-[#ff3d00] border-t-transparent" />
        </div>
      </AuthLayout>
    );
  }

  return (
    <AuthLayout>
      <AuthScreenTopBar title={isNative ? "ご利用前の確認" : undefined} />
      {!isNative ? (
        <h2 className="text-2xl font-semibold text-[#eeeaf4]">ご利用前の確認</h2>
      ) : null}
      <p className="mt-2 text-sm text-[#9994a8]">
        mazare は酒類に関連するサービスです。続行する前に以下をご確認ください。
      </p>

      <form onSubmit={handleSubmit} className="mt-8 space-y-6">
        <AccountComplianceFields
          idPrefix="gate"
          ageConfirmed={ageConfirmed}
          termsAccepted={termsAccepted}
          onAgeConfirmedChange={setAgeConfirmed}
          onTermsAcceptedChange={setTermsAccepted}
        />

        {error ? (
          <p className="rounded-lg border border-red-500/30 bg-red-500/10 px-4 py-3 text-sm text-red-400">
            {error}
          </p>
        ) : null}

        <button
          type="submit"
          disabled={submitting || !accountComplianceFormValid(ageConfirmed, termsAccepted)}
          className="w-full rounded-lg bg-[#ff3d00] px-4 py-3 text-sm font-semibold text-white transition hover:bg-[#e63600] disabled:cursor-not-allowed disabled:opacity-60"
        >
          {submitting ? "保存中…" : "同意して続ける"}
        </button>
      </form>
    </AuthLayout>
  );
}