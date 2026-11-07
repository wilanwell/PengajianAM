// deno-lint-ignore no-import-prefix -- Pinned inline import matches existing deployed Edge Functions.
import { createClient } from "npm:@supabase/supabase-js@2.118.0";
import { readProjectKey } from "../_shared/project-key.ts";
import { handle } from "./handler.ts";
import { selectWithGroq, selectWithOpenAi } from "./provider.ts";
export async function serve(request: Request): Promise<Response> {
  const url = Deno.env.get("SUPABASE_URL");
  const key = readProjectKey("SUPABASE_SECRET_KEYS", [
    "SUPABASE_SECRET_KEY",
    "SUPABASE_SERVICE_ROLE_KEY",
  ]);
  if (!url || !key) return new Response(null, { status: 503 });
  const admin = createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: {
      fetch: (input, init) =>
        fetch(input, { ...init, signal: AbortSignal.timeout(5000) }),
    },
  });
  const provider = Deno.env.get("PRACTICE_AI_PROVIDER");
  const supported = provider === "openai" || provider === "groq";
  const aiKey = provider === "openai"
    ? Deno.env.get("PRACTICE_AI_OPENAI_KEY")
    : Deno.env.get("PRACTICE_AI_GROQ_KEY");
  return await handle(request, {
    enabled: Deno.env.get("PRACTICE_AI_ENABLED") === "true" && supported &&
      !!aiKey,
    allowedUsers: new Set(
      (Deno.env.get("PRACTICE_AI_USER_IDS") ?? "").split(",").map((s) =>
        s.trim()
      ).filter(Boolean),
    ),
    authenticate: async (token) => {
      const { data, error } = await admin.auth.getUser(token);
      return error || !data.user || data.user.is_anonymous
        ? null
        : data.user.id;
    },
    reserve: async (user) => {
      const { data, error } = await admin.rpc("reserve_practice_ai_call", {
        p_user_id: user,
      });
      return !error && data === true;
    },
    select: (entry) =>
      provider === "openai"
        ? selectWithOpenAi(entry, aiKey!)
        : selectWithGroq(entry, aiKey!),
  });
}
if (import.meta.main) Deno.serve(serve);
