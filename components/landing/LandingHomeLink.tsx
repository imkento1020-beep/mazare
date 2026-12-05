"use client";

import type { ReactNode } from "react";
import { markGuestOnboardingCompleted } from "@/lib/onboarding/guestOnboarding";

type LandingHomeLinkProps = {
  className?: string;
  children: ReactNode;
};

/**
 * ランディングからホームへ。フルページ遷移で Safari / PWA のクライアント遷移エラーを避け、
 * オンボーディングを完了扱いにしてフィードをそのまま表示する。
 */
export default function LandingHomeLink({
  className,
  children,
}: LandingHomeLinkProps) {
  return (
    <a
      href="/home"
      className={className}
      onClick={() => {
        markGuestOnboardingCompleted();
      }}
    >
      {children}
    </a>
  );
}