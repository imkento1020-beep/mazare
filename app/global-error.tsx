"use client";

import { useEffect } from "react";

export default function GlobalError({
  error,
  reset,
}: {
  error: Error & { digest?: string };
  reset: () => void;
}) {
  useEffect(() => {
    console.error(error);
  }, [error]);

  return (
    <html lang="ja">
      <body className="flex min-h-dvh flex-col items-center justify-center bg-[#080810] px-6 text-center text-[#eeeaf4]">
        <p className="text-sm font-semibold text-[#ffaa00]">
          ページを表示できませんでした
        </p>
        <p className="mt-3 max-w-sm text-sm text-[#9994a8]">
          通信状況やキャッシュの影響で一時的にエラーになることがあります。再読み込みをお試しください。
        </p>
        <div className="mt-8 flex flex-wrap items-center justify-center gap-3">
          <button
            type="button"
            onClick={() => reset()}
            className="rounded-lg border border-white/15 bg-[#111118] px-5 py-2.5 text-sm font-bold"
          >
            もう一度試す
          </button>
          <button
            type="button"
            onClick={() => window.location.reload()}
            className="rounded-lg bg-[#ff3d00] px-5 py-2.5 text-sm font-bold text-white"
          >
            ページを再読み込み
          </button>
        </div>
      </body>
    </html>
  );
}