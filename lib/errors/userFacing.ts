import { getAuthErrorMessage } from "@/lib/auth/errors";
import {
  formatSupabaseError,
  isJwtAuthError,
  isMissingTableError,
  missingTableMessage,
} from "@/lib/supabase/errors";

export type UserFacingContext =
  | "generic"
  | "load"
  | "save"
  | "send"
  | "search"
  | "delete"
  | "upload"
  | "auth"
  | "login"
  | "signup"
  | "reset"
  | "resend";

const JA_RE = /[\u3040-\u30ff\u3400-\u9fff\uFF66-\uFF9D]/;

function containsJapanese(text: string) {
  return JA_RE.test(text);
}

function looksTechnical(text: string) {
  const lower = text.toLowerCase();
  return (
    lower.includes("select ") ||
    lower.includes("insert ") ||
    lower.includes("relation ") ||
    lower.includes("column ") ||
    lower.includes("violates") ||
    lower.includes("postgres") ||
    lower.includes("schema cache") ||
    lower.includes("could not find the")
  );
}

function isUserFacingJapanese(text: string) {
  return containsJapanese(text) && !looksTechnical(text);
}

function fallback(context: UserFacingContext): string {
  switch (context) {
    case "load":
      return "読み込みに失敗しました。もう一度お試しください。";
    case "save":
      return "保存に失敗しました。もう一度お試しください。";
    case "send":
      return "送信に失敗しました。もう一度お試しください。";
    case "search":
      return "検索に失敗しました。もう一度お試しください。";
    case "delete":
      return "削除に失敗しました。もう一度お試しください。";
    case "upload":
      return "アップロードに失敗しました。もう一度お試しください。";
    case "auth":
    case "login":
      return "ログインに失敗しました。もう一度お試しください。";
    case "signup":
      return "アカウントの作成に失敗しました。もう一度お試しください。";
    case "reset":
      return "パスワードの再設定に失敗しました。もう一度お試しください。";
    case "resend":
      return "確認メールの送信に失敗しました。もう一度お試しください。";
    default:
      return "うまくいきませんでした。もう一度お試しください。";
  }
}

function mapRawMessage(message: string, context: UserFacingContext): string {
  const trimmed = message.trim();
  if (!trimmed) return fallback(context);

  if (isUserFacingJapanese(trimmed)) {
    return trimmed;
  }

  if (
    context === "login" ||
    context === "signup" ||
    context === "reset" ||
    context === "resend" ||
    context === "auth"
  ) {
    const authContext =
      context === "signup"
        ? "signup"
        : context === "reset"
          ? "reset"
          : context === "resend"
            ? "resend"
            : "login";
    return getAuthErrorMessage({ message: trimmed }, authContext);
  }

  const lower = trimmed.toLowerCase();

  if (isJwtAuthError(trimmed)) {
    return formatSupabaseError(trimmed);
  }

  if (isMissingTableError(trimmed, "notifications")) {
    return missingTableMessage("notifications");
  }
  if (isMissingTableError(trimmed, "comments")) {
    return missingTableMessage("comments");
  }
  if (
    lower.includes("schema cache") ||
    lower.includes("could not find the table") ||
    lower.includes("could not find the function")
  ) {
    return "いまはこの機能を利用できません。しばらくしてからもう一度お試しください。";
  }

  if (
    lower.includes("rate limit") ||
    lower.includes("too many requests") ||
    lower.includes("over_request_rate_limit")
  ) {
    return "リクエストが多すぎます。しばらく待ってから再度お試しください。";
  }

  if (
    lower.includes("failed to fetch") ||
    lower.includes("network") ||
    lower.includes("networkerror") ||
    lower.includes("timed out") ||
    lower.includes("timeout")
  ) {
    return "ネットワークエラーが発生しました。接続を確認して再度お試しください。";
  }

  if (lower.includes("bucket not found")) {
    return "メディアの保存先を準備中です。しばらくしてからもう一度お試しください。";
  }

  if (lower.includes("duplicate") || lower.includes("23505")) {
    return "すでに処理済みです。";
  }

  if (
    lower.includes("row-level security") ||
    lower.includes("permission denied") ||
    lower.includes("42501")
  ) {
    return "操作を行う権限がありません。";
  }

  const formatted = formatSupabaseError(trimmed);
  if (formatted !== trimmed && containsJapanese(formatted)) {
    return formatted;
  }

  return fallback(context);
}

type ErrorLike = { message?: string; code?: string };

export function userFacingMessage(
  input: unknown,
  context: UserFacingContext = "generic",
): string {
  if (input == null) return fallback(context);

  if (typeof input === "string") {
    return mapRawMessage(input, context);
  }

  if (input instanceof Error) {
    return userFacingMessage(input.message, context);
  }

  if (typeof input === "object" && input !== null && "message" in input) {
    const msg = String((input as ErrorLike).message ?? "");
    return mapRawMessage(msg, context);
  }

  return fallback(context);
}

/** Postgrest / Supabase クライアントの error を API レスポンス用に変換 */
export function userFacingFromPostgrest(
  error: ErrorLike | null | undefined,
  context: UserFacingContext = "load",
): string | null {
  if (!error?.message) return null;
  return userFacingMessage(error, context);
}