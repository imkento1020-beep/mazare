import { sendEmail } from "@/lib/email/sendgrid";

export async function notifyAdminNewReport(input: {
  targetType: string;
  targetId: string;
  reason: string;
}) {
  const to = process.env.ADMIN_NOTIFY_EMAIL?.trim();
  if (!to) return;

  const text = `target: ${input.targetType}\nid: ${input.targetId}\nreason: ${input.reason}\n\n/admin/reports で確認してください。`;

  await sendEmail({
    to,
    subject: `[mazare] 新しい通報: ${input.targetType}`,
    text,
    html: text.replace(/\n/g, "<br>"),
  });
}