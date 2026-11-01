import { createClient } from "npm:@supabase/supabase-js@2";

const emailPattern = /^[^@\s]+@mhs\.unhasy\.ac\.id$/i;

const appCallbackUrl =
  "com.jamilalfaris.sipinjamfti://login-callback/?type=school-email-verified";

function resultPage(status: "invalid" | "error" | "success"): Response {
  const appWebUrl = Deno.env.get("APP_WEB_URL")?.trim();
  if (!appWebUrl) {
    return Response.redirect(
      `${appCallbackUrl}&verification_status=${status}`,
      302,
    );
  }

  const baseUrl = new URL(appWebUrl);
  if (baseUrl.protocol !== "https:") {
    throw new Error("APP_WEB_URL must use HTTPS.");
  }
  const pageUrl = new URL("/email-verification-result.html", baseUrl);
  pageUrl.searchParams.set("status", status);
  return Response.redirect(pageUrl.toString(), 302);
}

Deno.serve(async (request) => {
  if (request.method !== "GET") {
    return resultPage("error");
  }

  const url = new URL(request.url);
  const tokenHash = url.searchParams.get("token_hash");
  const type = url.searchParams.get("type");
  if (!tokenHash || (type !== "signup" && type !== "magiclink")) {
    return resultPage("invalid");
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    console.error("Email verification function is missing Supabase configuration.");
    return resultPage("error");
  }

  const authClient = createClient(supabaseUrl, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: verification, error: verificationError } =
    await authClient.auth.verifyOtp({
      token_hash: tokenHash,
      type,
    });
  const user = verification.user;
  const email = user?.email?.toLowerCase() ?? "";
  if (
    verificationError ||
    !user ||
    user.user_metadata?.school_email_verification !== true ||
    !user.email_confirmed_at ||
    !emailPattern.test(email)
  ) {
    return resultPage("invalid");
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: ownerId, error: completionError } = await adminClient.rpc(
    "complete_school_email_verification",
    {
      p_email: email,
      p_verified_user_id: user.id,
    },
  );
  if (completionError || typeof ownerId !== "string") {
    console.error("Could not save verified student email:", completionError);
    return resultPage("error");
  }

  if (ownerId !== user.id) {
    const { error: deleteError } = await adminClient.auth.admin.deleteUser(user.id);
    if (deleteError) {
      console.error("Could not remove temporary verification account:", deleteError);
    }
  }

  return resultPage("success");
});
