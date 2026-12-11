// Supabase Edge Function (Deno): FCM HTTP v1 Push Notification Dispatcher
// Supports isolated schemas: vifutboldev | vifutbolprod
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const ALLOWED_SCHEMAS = new Set(["vifutboldev", "vifutbolprod"]);
const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

interface PushRequest {
  schema: string;
  user_account_ids: string[];
  title: string;
  body: string;
  data?: Record<string, string>;
}

function base64UrlEncode(input: Uint8Array): string {
  let binary = "";
  for (let i = 0; i < input.length; i++) {
    binary += String.fromCharCode(input[i]);
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const clean = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s+/g, "");
  const binary = atob(clean);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes.buffer;
}

async function getGoogleAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64UrlEncode(
    new TextEncoder().encode(JSON.stringify({ alg: "RS256", typ: "JWT" })),
  );
  const claim = base64UrlEncode(
    new TextEncoder().encode(
      JSON.stringify({
        iss: sa.client_email,
        scope: FCM_SCOPE,
        aud: "https://oauth2.googleapis.com/token",
        iat: now,
        exp: now + 3600,
      }),
    ),
  );

  const signingInput = new TextEncoder().encode(`${header}.${claim}`);
  const cryptoKey = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", cryptoKey, signingInput),
  );
  const jwt = `${header}.${claim}.${base64UrlEncode(signature)}`;

  const tokenResp = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });

  if (!tokenResp.ok) {
    throw new Error(`OAuth2 token error: ${tokenResp.status}`);
  }
  const tokenJson = await tokenResp.json();
  return tokenJson.access_token;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const fcmSaRaw = Deno.env.get("FCM_SERVICE_ACCOUNT_JSON") ?? "";

  if (!supabaseUrl || !serviceRoleKey || !fcmSaRaw) {
    return new Response(
      JSON.stringify({ error: "Missing server push environment configuration" }),
      { status: 500, headers: { "Content-Type": "application/json" } },
    );
  }

  let payload: PushRequest;
  try {
    payload = await req.json();
  } catch {
    return new Response(JSON.stringify({ error: "Invalid JSON body" }), {
      status: 400,
      headers: { "Content-Type": "application/json" },
    });
  }

  if (!ALLOWED_SCHEMAS.has(payload.schema)) {
    return new Response(
      JSON.stringify({ error: "schema must be vifutboldev or vifutbolprod" }),
      { status: 400, headers: { "Content-Type": "application/json" } },
    );
  }

  if (
    !Array.isArray(payload.user_account_ids) ||
    payload.user_account_ids.length === 0 ||
    !payload.title?.trim() ||
    !payload.body?.trim()
  ) {
    return new Response(
      JSON.stringify({
        error: "user_account_ids, title, and body are required",
      }),
      { status: 400, headers: { "Content-Type": "application/json" } },
    );
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    db: { schema: payload.schema },
  });

  const { data: rows, error: queryError } = await supabase
    .from("user_device_tokens")
    .select("id, token")
    .in("user_account_id", payload.user_account_ids);

  if (queryError) {
    return new Response(
      JSON.stringify({ error: `Failed to query device tokens: ${queryError.message}` }),
      { status: 500, headers: { "Content-Type": "application/json" } },
    );
  }

  const devices = (rows ?? []) as Array<{ id: string; token: string }>;
  if (devices.length === 0) {
    return new Response(
      JSON.stringify({
        schema: payload.schema,
        attempted: 0,
        sent: 0,
        pruned: 0,
        failed: 0,
      }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  }

  const sa = JSON.parse(fcmSaRaw) as ServiceAccount;
  const accessToken = await getGoogleAccessToken(sa);
  const endpoint = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;

  const stringData: Record<string, string> = {
    title: payload.title,
    body: payload.body,
    ...(payload.data ?? {}),
  };

  let sent = 0;
  let pruned = 0;
  let failed = 0;
  const invalidIds: string[] = [];

  for (const device of devices) {
    const resp = await fetch(endpoint, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token: device.token,
          notification: {
            title: payload.title,
            body: payload.body,
          },
          data: stringData,
          android: {
            priority: "HIGH",
            notification: {
              channel_id: "vifutbol_high_importance",
            },
          },
          apns: {
            payload: {
              aps: {
                sound: "default",
              },
            },
          },
        },
      }),
    });

    if (resp.ok) {
      sent++;
    } else {
      const errText = await resp.text();
      if (
        resp.status === 404 ||
        errText.includes("UNREGISTERED") ||
        errText.includes("INVALID_ARGUMENT")
      ) {
        invalidIds.push(device.id);
        pruned++;
      } else {
        failed++;
      }
    }
  }

  if (invalidIds.length > 0) {
    await supabase.from("user_device_tokens").delete().in("id", invalidIds);
  }

  return new Response(
    JSON.stringify({
      schema: payload.schema,
      attempted: devices.length,
      sent,
      pruned,
      failed,
    }),
    { status: 200, headers: { "Content-Type": "application/json" } },
  );
});
