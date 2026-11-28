const recoveryCallback =
  "com.jamilalfaris.sipinjamfti://login-callback/";
const tokenHashPattern = /^[A-Za-z0-9._~-]{20,256}$/;

Deno.serve((request) => {
  if (request.method !== "GET") {
    return new Response("Method not allowed.", {
      status: 405,
      headers: { Allow: "GET", "Cache-Control": "no-store" },
    });
  }

  const tokenHash = new URL(request.url).searchParams.get("token_hash");
  if (tokenHash === null || !tokenHashPattern.test(tokenHash)) {
    return new Response("Invalid or missing recovery link.", {
      status: 400,
      headers: { "Cache-Control": "no-store" },
    });
  }

  const callback = new URL(recoveryCallback);
  callback.searchParams.set("token_hash", tokenHash);
  callback.searchParams.set("type", "recovery");
  return new Response(null, {
    status: 302,
    headers: {
      "Cache-Control": "no-store",
      "Location": callback.toString(),
      "Referrer-Policy": "no-referrer",
    },
  });
});
