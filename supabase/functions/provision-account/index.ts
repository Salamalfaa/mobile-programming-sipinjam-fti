import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return jsonResponse({ error: "Metode tidak didukung." }, 405);
  }

  const authorization = request.headers.get("Authorization");
  const token = authorization?.replace(/^Bearer\s+/i, "");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse({ error: "Konfigurasi server Supabase tidak lengkap." }, 500);
  }
  if (!token) {
    return jsonResponse({ error: "Sesi autentikasi diperlukan." }, 401);
  }

  const callerClient = createClient(supabaseUrl, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
  const { data: callerData, error: callerError } =
    await callerClient.auth.getUser(token);
  if (callerError || !callerData.user) {
    return jsonResponse({ error: "Sesi administrator tidak valid." }, 401);
  }
  const { data: callerProfile, error: profileError } = await callerClient
    .from("profiles")
    .select("role, is_active")
    .eq("id", callerData.user.id)
    .maybeSingle();
  if (profileError) {
    console.error("Could not verify account-provisioning role:", profileError);
    return jsonResponse({ error: "Role administrator tidak dapat diverifikasi." }, 500);
  }
  if (
    !callerProfile ||
    callerProfile.role !== "admin" ||
    callerProfile.is_active !== true
  ) {
    return jsonResponse({ error: "Hanya administrator aktif yang dapat membuat akun." }, 403);
  }

  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return jsonResponse({ error: "Format permintaan tidak valid." }, 400);
  }
  const email = typeof body.email === "string" ? body.email.trim().toLowerCase() : "";
  const password = typeof body.password === "string" ? body.password : "";
  const name = typeof body.name === "string" ? body.name.trim() : "";
  const role = body.role;
  if (!email || email.length > 254 || !email.includes("@")) {
    return jsonResponse({ error: "Email tidak valid." }, 400);
  }
  if (password.length < 8 || password.length > 128) {
    return jsonResponse({ error: "Kata sandi harus terdiri dari 8 sampai 128 karakter." }, 400);
  }
  if (!name || name.length > 120) {
    return jsonResponse({ error: "Nama wajib diisi dan maksimal 120 karakter." }, 400);
  }
  if (role !== "admin" && role !== "mhs" && role !== "dosen") {
    return jsonResponse({ error: "Role akun tidak valid." }, 400);
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await adminClient.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
    user_metadata: { name },
    app_metadata: { role },
  });
  if (error || !data.user) {
    return jsonResponse({
      error: error?.message ?? "Akun tidak berhasil dibuat.",
    }, error?.status === 422 ? 409 : 400);
  }

  const { error: profileSaveError } = await adminClient.from("profiles").upsert({
    id: data.user.id,
    email,
    name,
    role,
  });
  if (profileSaveError) {
    await adminClient.auth.admin.deleteUser(data.user.id);
    return jsonResponse({ error: "Profil akun gagal disimpan." }, 500);
  }

  return jsonResponse({
    uid: data.user.id,
    email,
    name,
    role,
  });
});
