"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { checkPlatformAdminSession } from "@/lib/auth/checkPlatformAdminSession";
import { supabase } from "@/lib/supabase";
import LoadingScreen from "@/components/layout/LoadingScreen";

type ReportRow = {
  id: string;
  target_type: string;
  target_id: string;
  reason: string;
  detail: string | null;
  created_at: string;
};

export default function AdminReportsClient() {
  const router = useRouter();
  const [loading, setLoading] = useState(true);
  const [denied, setDenied] = useState<string | null>(null);
  const [reports, setReports] = useState<ReportRow[]>([]);
  const [busyId, setBusyId] = useState<string | null>(null);

  async function loadReports() {
    const {
      data: { session },
    } = await supabase.auth.getSession();
    if (!session?.access_token) return;

    const res = await fetch("/api/admin/reports", {
      headers: { Authorization: `Bearer ${session.access_token}` },
    });
    if (!res.ok) return;
    const json = (await res.json()) as { reports?: ReportRow[] };
    setReports(json.reports ?? []);
  }

  useEffect(() => {
    void (async () => {
      const access = await checkPlatformAdminSession();
      if (access.status === "unauthenticated") {
        router.replace("/login?next=/admin/reports");
        return;
      }
      if (access.status !== "admin") {
        setDenied(access.status === "forbidden" ? access.message : "利用できません");
        setLoading(false);
        return;
      }
      await loadReports();
      setLoading(false);
    })();
  }, [router]);

  async function act(reportId: string, action: string) {
    setBusyId(reportId);
    try {
      const {
        data: { session },
      } = await supabase.auth.getSession();
      if (!session?.access_token) return;

      await fetch("/api/admin/reports", {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${session.access_token}`,
        },
        body: JSON.stringify({ reportId, action }),
      });
      await loadReports();
    } finally {
      setBusyId(null);
    }
  }

  if (loading) {
    return <LoadingScreen message="通報一覧を読み込み中" />;
  }

  if (denied) {
    return (
      <div className="mx-auto max-w-lg px-6 py-16 text-center text-sm text-[#9994a8]">
        {denied}
      </div>
    );
  }

  return (
    <div className="mx-auto max-w-3xl space-y-4 px-4 py-8">
      <h1 className="text-xl font-black text-[#eeeaf4]">通報の管理</h1>
      {reports.length === 0 ? (
        <p className="text-sm text-[#9994a8]">未対応の通報はありません</p>
      ) : (
        reports.map((r) => (
          <div
            key={r.id}
            className="rounded-[14px] border border-white/7 bg-[#111118] p-4 text-sm"
          >
            <p className="font-bold text-[#eeeaf4]">
              {r.target_type} / {r.reason}
            </p>
            <p className="mt-1 text-xs text-[#9994a8]">ID: {r.target_id}</p>
            <p className="mt-1 text-xs text-[#5a5668]">{r.created_at}</p>
            <div className="mt-3 flex flex-wrap gap-2">
              {r.target_type === "post" ? (
                <button
                  type="button"
                  disabled={busyId === r.id}
                  onClick={() => void act(r.id, "hide_post")}
                  className="rounded-full bg-[#ff3d00]/15 px-3 py-1 text-xs font-bold text-[#ff3d00]"
                >
                  投稿を非表示
                </button>
              ) : null}
              {r.target_type === "user" ? (
                <button
                  type="button"
                  disabled={busyId === r.id}
                  onClick={() => void act(r.id, "suspend_user")}
                  className="rounded-full bg-[#ff3d00]/15 px-3 py-1 text-xs font-bold text-[#ff3d00]"
                >
                  ユーザーを停止
                </button>
              ) : null}
              <button
                type="button"
                disabled={busyId === r.id}
                onClick={() => void act(r.id, "dismiss")}
                className="rounded-full border border-white/15 px-3 py-1 text-xs font-bold text-[#9994a8]"
              >
                問題なしとして閉じる
              </button>
            </div>
          </div>
        ))
      )}
    </div>
  );
}