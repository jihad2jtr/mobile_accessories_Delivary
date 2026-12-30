// Supabase Edge Function: send-push-notification
// تُستدعى عبر Database Webhook عند INSERT على جدول public.notifications
// المتغيرات المطلوبة في Supabase Edge Function Secrets:
//   FIREBASE_SERVICE_ACCOUNT = محتوى ملف Service Account JSON من Firebase Console
// (تتوفر SUPABASE_URL و SUPABASE_SERVICE_ROLE_KEY تلقائياً داخل Supabase Edge Functions)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface NotificationRecord {
  id?: number;
  target_role?: string;
  recipient_id?: string | null;
  type?: string;
  title?: string;
  body?: string | null;
  image_url?: string | null;
  data?: Record<string, unknown>;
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

Deno.serve(async (req) => {
  try {
    const body = await req.json();
    const record: NotificationRecord = body.record ?? body;

    const saRaw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
    if (!saRaw) {
      return new Response(
        JSON.stringify({ error: "Missing FIREBASE_SERVICE_ACCOUNT secret" }),
        { status: 500 },
      );
    }
    const sa = JSON.parse(saRaw);

    let targetToken: string | null = null;
    let targetTopic: string | null = null;

    if (record.recipient_id) {
      const supabase = createClient(
        Deno.env.get("SUPABASE_URL")!,
        Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
      );
      const { data: profile } = await supabase
        .from("profiles")
        .select("fcm_token")
        .eq("id", record.recipient_id)
        .maybeSingle();

      targetToken = profile?.fcm_token ?? null;
      if (!targetToken) {
        return new Response(
          JSON.stringify({ skipped: true, reason: "No fcm_token for user" }),
          { status: 200 },
        );
      }
    } else {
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

    const stringData: Record<string, string> = {
      type: String(record.type ?? "info"),
      notification_id: String(record.id ?? ""),
    };
    if (imageUrl) {
      stringData["image_url"] = imageUrl;
    }
    if (record.data && typeof record.data === "object") {
      for (const [k, v] of Object.entries(record.data)) {
        if (v !== null && v !== undefined) stringData[k] = String(v);
      }
    }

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

    return new Response(JSON.stringify({ ok: fcmRes.ok, fcm: fcmJson }), {
      status: fcmRes.ok ? 200 : 500,
      headers: { "Content-Type": "application/json" },
    });
  } catch (e) {
    return new Response(JSON.stringify({ error: String(e) }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
