// Supabase Edge Function: send-push-notification
// تُستدعى عبر التطبيق (بجلسة مستخدم معتمدة) أو عبر Database Webhook (pg_net)
// المتغيرات المطلوبة في Supabase Edge Function Secrets:
//   FIREBASE_SERVICE_ACCOUNT = محتوى ملف Service Account JSON من Firebase Console
//   PUSH_WEBHOOK_SECRET      = مفتاح سري مشترك مع pg_net/Vault للـ Database Trigger
// (تتوفر SUPABASE_URL و SUPABASE_SERVICE_ROLE_KEY تلقائياً داخل Supabase Edge Functions)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface NotificationRecord {
  id?: number | string;
  target_role?: string;
  recipient_id?: string | null;
  type?: string;
  title?: string;
  body?: string | null;
  image_url?: string | null;
  data?: Record<string, unknown>;
}

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-push-webhook-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const FCM_RESERVED_EXACT_KEYS = new Set([
  "from",
  "notification",
  "collapse_key",
  "message_type",
]);

function isFcmReservedKey(key: string): boolean {
  const lower = key.toLowerCase();
  return (
    FCM_RESERVED_EXACT_KEYS.has(lower) ||
    lower.startsWith("google.") ||
    lower.startsWith("gcm.")
  );
}

function sanitizeFcmData(
  record: NotificationRecord,
  imageUrl: string | null,
): Record<string, string> {
  const notifId =
    record.id ??
    (record.data && record.data["notification_id"] != null
      ? record.data["notification_id"]
      : "");

  const stringData: Record<string, string> = {
    type: String(record.type ?? "info"),
    notification_id: String(notifId ?? ""),
  };
  if (imageUrl) {
    stringData["image_url"] = imageUrl;
  }

  if (record.data && typeof record.data === "object") {
    for (const [rawKey, v] of Object.entries(record.data)) {
      if (v === null || v === undefined) continue;
      // إعادة تسمية المفتاح المحجوز message_type تلقائياً لدعم النسخ القديمة من التطبيق
      const key =
        rawKey.toLowerCase() === "message_type" ? "chat_message_type" : rawKey;
      if (isFcmReservedKey(key)) continue;
      stringData[key] = typeof v === "object" ? JSON.stringify(v) : String(v);
    }
  }
  return stringData;
}

function base64UrlEncode(input: Uint8Array | string): string {
  const bytes =
    typeof input === "string" ? new TextEncoder().encode(input) : input;
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const b64 = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s+/g, "");
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes.buffer;
}

async function getGoogleAccessToken(serviceAccount: {
  client_email: string;
  private_key: string;
}): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const payload = base64UrlEncode(
    JSON.stringify({
      iss: serviceAccount.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    }),
  );

  const signingInput = `${header}.${payload}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(serviceAccount.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(signingInput),
  );
  const jwt = `${signingInput}.${base64UrlEncode(new Uint8Array(signature))}`;

  const tokenRes = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  const tokenJson = await tokenRes.json();
  if (!tokenRes.ok) {
    throw new Error(`Google OAuth error: ${JSON.stringify(tokenJson)}`);
  }
  return tokenJson.access_token;
}

function jsonResponse(payload: unknown, status = 200): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
  });
}

function isUnregisteredFcmError(fcmJson: unknown): boolean {
  if (!fcmJson || typeof fcmJson !== "object") return false;
  const err = (fcmJson as Record<string, unknown>).error;
  if (!err || typeof err !== "object") return false;
  const errObj = err as Record<string, unknown>;
  if (errObj.status === "NOT_FOUND") return true;
  if (Array.isArray(errObj.details)) {
    return errObj.details.some(
      (d) =>
        d &&
        typeof d === "object" &&
        (d as Record<string, unknown>).errorCode === "UNREGISTERED",
    );
  }
  return false;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, serviceRoleKey);

    // 1) التحقق من الهوية: إما عبر سر الـ Webhook الداخلي أو جلسة مستخدم معتمدة
    const webhookSecret = Deno.env.get("PUSH_WEBHOOK_SECRET");
    const reqSecret = req.headers.get("x-push-webhook-secret");
    const isInternalWebhook =
      Boolean(webhookSecret) &&
      Boolean(reqSecret) &&
      reqSecret === webhookSecret;

    let callerRole: string | null = null;
    if (!isInternalWebhook) {
      const authHeader = req.headers.get("authorization") ?? "";
      const token = authHeader.toLowerCase().startsWith("bearer ")
        ? authHeader.slice(7).trim()
        : "";
      if (!token) {
        return jsonResponse({ error: "Unauthorized" }, 401);
      }

      if (token === serviceRoleKey) {
        callerRole = "service_role";
      } else {
        const { data: userRes, error: authErr } =
          await supabase.auth.getUser(token);
        if (authErr || !userRes?.user) {
          return jsonResponse({ error: "Invalid session token" }, 401);
        }
        const { data: callerProfile } = await supabase
          .from("profiles")
          .select("role, is_active, is_banned")
          .eq("id", userRes.user.id)
          .maybeSingle();

        if (
          !callerProfile ||
          callerProfile.is_active === false ||
          callerProfile.is_banned === true
        ) {
          return jsonResponse({ error: "Forbidden account" }, 403);
        }
        callerRole = callerProfile.role as string;
      }
    }

    const body = await req.json();
    const record: NotificationRecord = body.record ?? body;

    const saRaw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
    if (!saRaw) {
      return jsonResponse(
        { error: "Missing FIREBASE_SERVICE_ACCOUNT secret" },
        500,
      );
    }
    const sa = JSON.parse(saRaw);

    let targetToken: string | null = null;
    let targetTopic: string | null = null;

    if (record.recipient_id) {
      const { data: profile } = await supabase
        .from("profiles")
        .select("role, fcm_token")
        .eq("id", record.recipient_id)
        .maybeSingle();

      // منع إرسال العميل إشعاراً لعميل آخر (التحقق من دور المستلم الفعلي)
      if (
        callerRole === "customer" &&
        profile &&
        profile.role !== "admin" &&
        profile.role !== "distributor"
      ) {
        return jsonResponse(
          { error: "Customers may only notify admins or distributors" },
          403,
        );
      }

      targetToken = profile?.fcm_token ?? null;
      if (!targetToken) {
        return jsonResponse(
          { skipped: true, reason: "No fcm_token for user" },
          200,
        );
      }
    } else {
      // البث الجماعي (Topic):
      // - العميل والمندوب يُسمح لهما فقط بإشعار الإدارة (admins) في سياق الطلبات/الشات
      // - البث للعملاء (customers) أو الكل (all_users) حصري للإدارة أو الـ Webhook الداخلي
      if (
        !isInternalWebhook &&
        callerRole !== "admin" &&
        callerRole !== "service_role"
      ) {
        if (record.target_role !== "admin") {
          return jsonResponse(
            { error: "Only admins may send broadcast topic notifications" },
            403,
          );
        }
      }

      switch (record.target_role) {
        case "admin":
          targetTopic = "admins";
          break;
        case "distributor":
          targetTopic = "distributors";
          break;
        case "customer":
          targetTopic = "customers";
          break;
        default:
          targetTopic = "all_users";
      }
    }

    const accessToken = await getGoogleAccessToken(sa);
    const fcmUrl = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;

    const imageUrl =
      (typeof record.image_url === "string" && record.image_url.trim()) ||
      (record.data && typeof record.data["image_url"] === "string"
        ? String(record.data["image_url"]).trim()
        : "") ||
      null;

    const stringData = sanitizeFcmData(record, imageUrl);

    const notificationPayload: Record<string, string> = {
      title: record.title ?? "تنبيه جديد",
      body: record.body ?? "",
    };
    if (imageUrl) {
      notificationPayload.image = imageUrl;
    }

    const androidNotification: Record<string, string> = {
      channel_id: "masar_notifications",
      sound: "default",
    };
    if (imageUrl) {
      androidNotification.image = imageUrl;
    }

    const message: Record<string, unknown> = {
      notification: notificationPayload,
      data: stringData,
      android: {
        priority: "HIGH",
        notification: androidNotification,
      },
    };
    if (targetToken) {
      message.token = targetToken;
    } else if (targetTopic) {
      message.topic = targetTopic;
    }

    const fcmRes = await fetch(fcmUrl, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ message }),
    });
    const fcmJson = await fcmRes.json();

    if (!fcmRes.ok) {
      console.error(
        `FCM send failed (status=${fcmRes.status}, type=${record.type ?? "info"}, recipient=${record.recipient_id ?? targetTopic}):`,
        JSON.stringify(fcmJson),
      );

      // تنظيف الرموز المنتهية/المحذوفة تلقائياً بدلاً من إرجاع 500
      if (record.recipient_id && isUnregisteredFcmError(fcmJson)) {
        await supabase
          .from("profiles")
          .update({ fcm_token: null })
          .eq("id", record.recipient_id)
          .eq("fcm_token", targetToken);

        return jsonResponse(
          {
            ok: false,
            skipped: true,
            reason: "Stale FCM token cleared",
            fcm: fcmJson,
          },
          200,
        );
      }
    }

    return jsonResponse(
      { ok: fcmRes.ok, fcm: fcmJson },
      fcmRes.ok ? 200 : 500,
    );
  } catch (e) {
    console.error("send-push-notification unhandled error:", e);
    return jsonResponse({ error: String(e) }, 500);
  }
});
