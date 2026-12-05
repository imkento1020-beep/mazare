"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import HomeDesktopFeed from "@/app/home/HomeDesktopFeed";
import HomeMobileReelsFeed from "@/app/home/HomeMobileReelsFeed";
import LoadingScreen from "@/components/layout/LoadingScreen";
import { useHomeLayout } from "@/hooks/useHomeLayout";
import { hasCompletedGuestOnboarding } from "@/lib/onboarding/guestOnboarding";
import { isNativeApp } from "@/lib/native/capacitor";

export default function HomePageClient() {
  const router = useRouter();
  const layout = useHomeLayout();
  const [ready, setReady] = useState(false);

  useEffect(() => {
    if (isNativeApp()) {
      setReady(true);
      return;
    }
    if (!hasCompletedGuestOnboarding()) {
      router.replace("/onboarding");
      return;
    }
    setReady(true);
  }, [router]);

  if (!ready) {
    return (
      <LoadingScreen
        branded
        message="フィードを読み込んでいます"
        submessage="今夜の投稿を集めています"
      />
    );
  }

  if (layout === "desktop") {
    return <HomeDesktopFeed />;
  }

  return <HomeMobileReelsFeed />;
}
