"use client";

import { useEffect } from "react";
import { MOBILE_HOME_SLIDE_HEIGHT } from "@/lib/layout/nav";

const TAB_SELECTOR = '[data-mazare-bottom-nav="guest"]';

/**
 * 1リール = タブ上までの可視高さ（px）。Capacitor で env() が効かない環境向け。
 */
export function useHomeReelViewport(enabled: boolean) {
  useEffect(() => {
    if (!enabled) return;

    const root = document.documentElement;

    function measure() {
      const tab = document.querySelector(TAB_SELECTOR);
      const tabTop = tab?.getBoundingClientRect().top;
      const vv = window.visualViewport;
      const vvOffsetTop = vv?.offsetTop ?? 0;

      let slidePx: number;
      if (typeof tabTop === "number" && tabTop > 0) {
        slidePx = Math.round(tabTop - vvOffsetTop);
      } else {
        const h = vv?.height ?? window.innerHeight;
        slidePx = Math.round(h - 84);
      }

      if (slidePx > 200) {
        root.style.setProperty("--home-reel-slide-height", `${slidePx}px`);
      } else {
        root.style.removeProperty("--home-reel-slide-height");
      }

      const safeTop = Math.round(
        Math.max(vvOffsetTop, 0),
      );
      root.style.setProperty("--home-reel-safe-top", `${safeTop}px`);
    }

    measure();
    const raf = requestAnimationFrame(measure);
    const t = window.setTimeout(measure, 120);

    const vv = window.visualViewport;
    vv?.addEventListener("resize", measure);
    vv?.addEventListener("scroll", measure);
    window.addEventListener("resize", measure);
    window.addEventListener("orientationchange", measure);

    const tab = document.querySelector(TAB_SELECTOR);
    const ro =
      tab && typeof ResizeObserver !== "undefined"
        ? new ResizeObserver(measure)
        : null;
    if (tab && ro) ro.observe(tab);

    return () => {
      cancelAnimationFrame(raf);
      window.clearTimeout(t);
      vv?.removeEventListener("resize", measure);
      vv?.removeEventListener("scroll", measure);
      window.removeEventListener("resize", measure);
      window.removeEventListener("orientationchange", measure);
      ro?.disconnect();
      root.style.removeProperty("--home-reel-slide-height");
      root.style.removeProperty("--home-reel-safe-top");
    };
  }, [enabled]);
}

export function homeReelSlideHeightStyle(): { height: string } {
  return {
    height: `var(--home-reel-slide-height, ${MOBILE_HOME_SLIDE_HEIGHT})`,
  };
}

export function homeReelSafeTopPadding(): { paddingTop: string } {
  return {
    paddingTop:
      "max(var(--home-reel-safe-top, 0px), env(safe-area-inset-top, 0px), 3.25rem)",
  };
}