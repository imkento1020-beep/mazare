"use client";

import { useEffect, useRef, useState, type ReactNode } from "react";
import { usePathname, useRouter } from "next/navigation";
import { useAnonymousAuth } from "@/components/auth/AnonymousAuthProvider";
import { isRegisteredUser } from "@/lib/auth/anonymous";
import {
  complianceExemptPath,
  fetchAccountCompliance,
} from "@/lib/auth/accountCompliance";

type AccountComplianceGateProps = {
  children: ReactNode;
};

export default function AccountComplianceGate({
  children,
}: AccountComplianceGateProps) {
  const router = useRouter();
  const pathname = usePathname() ?? "/";
  const { user, ready } = useAnonymousAuth();
  const [checking, setChecking] = useState(false);
  const lastUserIdRef = useRef<string | null>(null);
  const compliantRef = useRef<boolean | null>(null);

  useEffect(() => {
    if (!ready || !isRegisteredUser(user)) {
      compliantRef.current = null;
      lastUserIdRef.current = null;
      return;
    }

    if (complianceExemptPath(pathname)) {
      return;
    }

    if (
      lastUserIdRef.current === user.id &&
      compliantRef.current === true
    ) {
      return;
    }

    let cancelled = false;
    setChecking(true);

    void (async () => {
      const { compliant, error } = await fetchAccountCompliance(user.id);
      if (cancelled) return;
      setChecking(false);
      lastUserIdRef.current = user.id;
      compliantRef.current = compliant;

      if (error) {
        console.warn("AccountComplianceGate:", error);
        return;
      }

      if (!compliant) {
        const next = encodeURIComponent(pathname);
        router.replace(`/account/compliance?next=${next}`);
      }
    })();

    return () => {
      cancelled = true;
    };
  }, [ready, user, pathname, router]);

  if (checking && isRegisteredUser(user) && !complianceExemptPath(pathname)) {
    return null;
  }

  return <>{children}</>;
}