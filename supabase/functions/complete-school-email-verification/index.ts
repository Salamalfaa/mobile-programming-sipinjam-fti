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
  if (!token || !supabaseUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse({ error: "Konfigurasi autentikasi backend tidak lengkap." }, 401);
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } =
    await userClient.auth.getUser(token);
  const user = userData.user;
  if (
    userError ||
    !user ||
    user.user_metadata?.school_email_verification !== true ||
    !user.email ||
    !user.email_confirmed_at ||
    !/^[^@\s]+@mhs\.unhasy\.ac\.id$/i.test(user.email)
  ) {
    return jsonResponse({ error: "Sesi verifikasi email mahasiswa tidak valid." }, 403);
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: ownerId, error: completionError } = await adminClient.rpc(
    "complete_school_email_verification",
    {
      p_email: user.email.toLowerCase(),
      p_verified_user_id: user.id,
    },
  );
  if (completionError || typeof ownerId !== "string") {
    return jsonResponse({
      error: completionError?.message ?? "Verifikasi email tidak dapat diselesaikan.",
    }, 400);
  }

  if (ownerId !== user.id) {
    const { error: deleteError } = await adminClient.auth.admin.deleteUser(user.id);
    if (deleteError) {
      console.error("Could not remove temporary school-email account:", deleteError);
      return jsonResponse({
        error: "Email sudah diverifikasi, tetapi sesi sementara gagal dibersihkan. Coba ulangi.",
      }, 500);
    }
  }

  return jsonResponse({ verified: true });
});
