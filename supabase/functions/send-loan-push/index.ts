import { createClient } from "npm:@supabase/supabase-js@2";

type LoanRow = {
  id: string;
  user_id: string;
  item_name?: string | null;
  borrower_name?: string | null;
  status: string;
};

type DatabaseWebhook = {
  type: "INSERT" | "UPDATE";
  table: string;
  schema: string;
  record: LoanRow;
  old_record: LoanRow | null;
};

type PushDevice = {
  token: string;
  user_id: string;
};

const webhookSecret = Deno.env.get("PUSH_WEBHOOK_SECRET") ?? "";
const projectId = Deno.env.get("FIREBASE_PROJECT_ID") ?? "";
const serviceAccountEmail = Deno.env.get("FIREBASE_CLIENT_EMAIL") ?? "";
const privateKey = (Deno.env.get("FIREBASE_PRIVATE_KEY") ?? "").replaceAll(
  "\\n",
  "\n",
);
const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

let cachedGoogleAccessToken: string | null = null;
let cachedGoogleTokenExpiresAt = 0;

function jsonResponse(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function secureEquals(left: string, right: string): boolean {
  if (left.length !== right.length) return false;
  let difference = 0;
  for (let index = 0; index < left.length; index++) {
    difference |= left.charCodeAt(index) ^ right.charCodeAt(index);
  }
  return difference === 0;
}

function encodeBase64Url(value: string | Uint8Array): string {
  const bytes = typeof value === "string" ? new TextEncoder().encode(value) : value;
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replaceAll("+", "-").replaceAll("/", "_").replace(/=+$/, "");
}

function decodePrivateKey(pem: string): Uint8Array {
  const encoded = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s/g, "");
  return Uint8Array.from(atob(encoded), (character) => character.charCodeAt(0));
}

async function getGoogleAccessToken(): Promise<string> {
  if (cachedGoogleAccessToken && Date.now() < cachedGoogleTokenExpiresAt) {
    return cachedGoogleAccessToken;
  }

  const issuedAt = Math.floor(Date.now() / 1000);
  const unsignedJwt = [
    encodeBase64Url(JSON.stringify({ alg: "RS256", typ: "JWT" })),
    encodeBase64Url(
      JSON.stringify({
        iss: serviceAccountEmail,
        scope: "https://www.googleapis.com/auth/firebase.messaging",
        aud: "https://oauth2.googleapis.com/token",
        iat: issuedAt,
        exp: issuedAt + 3600,
      }),
    ),
  ].join(".");

  const signingKey = await crypto.subtle.importKey(
    "pkcs8",
    decodePrivateKey(privateKey),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    signingKey,
    new TextEncoder().encode(unsignedJwt),
  );
  const assertion = `${unsignedJwt}.${encodeBase64Url(new Uint8Array(signature))}`;
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const result = await response.json();
  if (!response.ok || typeof result.access_token !== "string") {
    throw new Error(`Could not authenticate with Firebase: ${JSON.stringify(result)}`);
  }

  cachedGoogleAccessToken = result.access_token;
  cachedGoogleTokenExpiresAt = Date.now() + 55 * 60 * 1000;
  return cachedGoogleAccessToken;
}

function notificationFor(loan: LoanRow, isAdmin: boolean) {
  const item = loan.item_name?.trim() || "Barang";
  const borrower = loan.borrower_name?.trim();
  const subject = isAdmin && borrower ? `${item} - ${borrower}` : item;

  switch (loan.status) {
    case "pending":
      return isAdmin
        ? {
            title: "Pengajuan peminjaman baru",
            body: `${subject} menunggu persetujuan.`,
          }
        : {
            title: "Pengajuan peminjaman dikirim",
            body: `Pengajuan ${subject} menunggu persetujuan Administrator.`,
          };
    case "approved":
      return {
        title: "Peminjaman disetujui",
        body: `Pengajuan ${subject} telah disetujui.`,
      };
    case "active":
      return {
        title: "Barang berhasil dipinjam",
        body: `Peminjaman ${subject} telah dimulai.`,
      };
    case "returned":
      return {
        title: "Pengembalian tercatat",
        body: `Pengembalian ${subject} telah dicatat.`,
      };
    case "rejected":
      return {
        title: "Pengajuan peminjaman ditolak",
        body: `Pengajuan ${subject} tidak disetujui.`,
      };
    default:
      return {
        title: "Status peminjaman diperbarui",
        body: `Ada perubahan pada peminjaman ${subject}.`,
      };
  }
}

async function sendToDevice(
  accessToken: string,
  device: PushDevice,
  loan: LoanRow,
  adminIds: Set<string>,
  supabase: ReturnType<typeof createClient>,
): Promise<boolean> {
  const notification = notificationFor(loan, adminIds.has(device.user_id));
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token: device.token,
          notification,
          data: { loan_id: loan.id, status: loan.status },
          android: {
            priority: "HIGH",
            notification: {
              channel_id: "loan_activity",
              visibility: "PUBLIC",
              sound: "default",
            },
          },
        },
      }),
    },
  );

  if (response.ok) return true;

  const error = await response.text();
  console.error(`FCM delivery failed (${response.status}): ${error}`);
  if (response.status === 404 || error.includes("UNREGISTERED")) {
    const { error: deleteError } = await supabase
      .from("push_device_tokens")
      .delete()
      .eq("token", device.token);
    if (deleteError) console.error("Could not remove an expired FCM token:", deleteError);
  }
  return false;
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return jsonResponse(405, { error: "Method not allowed" });
  if (!webhookSecret || !secureEquals(request.headers.get("x-push-secret") ?? "", webhookSecret)) {
    return jsonResponse(401, { error: "Unauthorized" });
  }
  if (!projectId || !serviceAccountEmail || !privateKey || !supabaseUrl || !serviceRoleKey) {
    console.error("Loan push function is missing Firebase or Supabase secrets.");
    return jsonResponse(500, { error: "Push service is not configured" });
  }

  let payload: DatabaseWebhook;
  try {
    payload = await request.json();
  } catch {
    return jsonResponse(400, { error: "Invalid JSON" });
  }

  if (
    payload.schema !== "public" ||
    payload.table !== "loans" ||
    (payload.type !== "INSERT" && payload.type !== "UPDATE") ||
    !payload.record?.id ||
    !payload.record.user_id ||
    !payload.record.status
  ) {
    return jsonResponse(400, { error: "Invalid loan event" });
  }
  if (
    payload.type === "INSERT" && payload.record.status !== "pending"
  ) {
    return jsonResponse(200, { sent: 0, skipped: "not a new request" });
  }
  if (
    payload.type === "UPDATE" &&
    payload.old_record?.status === payload.record.status
  ) {
    return jsonResponse(200, { sent: 0, skipped: "status unchanged" });
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: admins, error: adminError } = await supabase
    .from("profiles")
    .select("id")
    .eq("role", "admin")
    .eq("is_active", true);
  if (adminError) {
    console.error("Could not find loan notification recipients:", adminError);
    return jsonResponse(500, { error: "Could not find notification recipients" });
  }

  const recipientIds = new Set<string>([payload.record.user_id]);
  for (const admin of admins ?? []) {
    if (typeof admin.id === "string") recipientIds.add(admin.id);
  }
  const { data: devices, error: deviceError } = await supabase
    .from("push_device_tokens")
    .select("token, user_id")
    .eq("enabled", true)
    .in("user_id", [...recipientIds]);
  if (deviceError) {
    console.error("Could not load push notification devices:", deviceError);
    return jsonResponse(500, { error: "Could not load notification devices" });
  }
  if (!devices?.length) return jsonResponse(200, { sent: 0 });

  const adminIds = new Set((admins ?? []).map((admin) => admin.id as string));
  try {
    const accessToken = await getGoogleAccessToken();
    const results = await Promise.all(
      (devices as PushDevice[]).map((device) =>
        sendToDevice(accessToken, device, payload.record, adminIds, supabase),
      ),
    );
    return jsonResponse(200, { sent: results.filter(Boolean).length });
  } catch (error) {
    console.error("Could not send loan push notification:", error);
    return jsonResponse(502, { error: "Push delivery failed" });
  }
});
