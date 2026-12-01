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

  const token = request.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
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
  const caller = callerData.user;
  if (callerError || !caller) {
    return jsonResponse({ error: "Sesi administrator tidak valid." }, 401);
  }
  const { data: callerProfile, error: callerProfileError } = await callerClient
    .from("profiles")
    .select("role, is_active")
    .eq("id", caller.id)
    .maybeSingle();
  if (callerProfileError) {
    console.error("Could not verify account-deletion role:", callerProfileError);
    return jsonResponse({ error: "Role administrator tidak dapat diverifikasi." }, 500);
  }
  if (
    !callerProfile ||
    callerProfile.role !== "admin" ||
    callerProfile.is_active !== true
  ) {
    return jsonResponse({ error: "Hanya administrator aktif yang dapat menghapus akun." }, 403);
  }

  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return jsonResponse({ error: "Format permintaan tidak valid." }, 400);
  }
  const userId = typeof body.userId === "string" ? body.userId.trim() : "";
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(userId)) {
    return jsonResponse({ error: "ID akun tidak valid." }, 400);
  }
  if (userId === caller.id) {
    return jsonResponse({ error: "Akun administrator yang sedang digunakan tidak dapat dihapus." }, 400);
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: profile, error: profileError } = await adminClient
    .from("profiles")
    .select("role, photo_path, ktm_path")
    .eq("id", userId)
    .maybeSingle();
  if (profileError) {
    console.error("Could not load account before deletion:", profileError);
    return jsonResponse({ error: "Data akun tidak dapat diperiksa." }, 500);
  }
  if (!profile || !["mhs", "dosen"].includes(profile.role)) {
    return jsonResponse({ error: "Akun mahasiswa atau dosen tidak ditemukan." }, 404);
  }

  const { data: activeLoans, error: loansError } = await adminClient
    .from("loans")
    .select("id")
    .eq("user_id", userId)
    .in("status", ["pending", "approved", "active"])
    .limit(1);
  if (loansError) {
    console.error("Could not check active loans before deletion:", loansError);
    return jsonResponse({ error: "Status pinjaman akun tidak dapat diperiksa." }, 500);
  }
  if (activeLoans.length > 0) {
    return jsonResponse({
      error: "Akun masih memiliki pinjaman yang belum selesai. Selesaikan atau tolak pinjaman terlebih dahulu.",
    }, 409);
  }

  const { error: deleteError } = await adminClient.auth.admin.deleteUser(userId);
  if (deleteError) {
    console.error("Could not delete managed Auth user:", deleteError);
    return jsonResponse({
      error: deleteError.message
              .toLowerCase()
              .includes("pinjaman yang belum selesai")
        ? "Akun masih memiliki pinjaman yang belum selesai."
        : "Akun gagal dihapus dari Supabase Auth.",
    }, 400);
  }

  const files = [profile.photo_path, profile.ktm_path]
    .filter((path): path is string => typeof path === "string" && path.length > 0);
  if (files.length > 0) {
    const { error: storageError } = await adminClient
      .storage
      .from("student-documents")
      .remove(files);
    if (storageError) {
      console.error("Could not remove deleted user's profile files:", storageError);
      return jsonResponse({
        deleted: true,
        warning: "Akun sudah dihapus, tetapi sebagian berkas profil perlu dibersihkan dari Storage.",
      });
    }
  }

  return jsonResponse({ deleted: true });
});
