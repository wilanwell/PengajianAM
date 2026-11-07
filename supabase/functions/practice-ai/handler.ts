import catalog from "./catalog.json" with { type: "json" };
const headers = {
  "Content-Type": "application/json",
  "Cache-Control": "no-store",
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (
  status: number,
  code: string,
  extra: Record<string, unknown> = {},
) => new Response(JSON.stringify({ code, ...extra }), { status, headers });
export interface Dependencies {
  enabled: boolean;
  allowedUsers: ReadonlySet<string>;
  authenticate: (token: string) => Promise<string | null>;
  reserve: (userId: string) => Promise<boolean>;
  select: (entry: typeof catalog.entries[number]) => Promise<unknown>;
}
export async function handle(
  request: Request,
  d: Dependencies,
): Promise<Response> {
  if (request.method === "OPTIONS") return new Response(null, { headers });
  if (request.method !== "POST") return reply(405, "method");
  const token = request.headers.get("authorization")?.match(/^Bearer (\S+)$/)
    ?.[1];
  if (!token) return reply(401, "sign_in");
  try {
    const user = await d.authenticate(token);
    if (!user) return reply(401, "sign_in");
    if (!d.enabled || !d.allowedUsers.has(user)) {
      return reply(503, "unavailable");
    }
    // Never accept arbitrary question text, prompt, identity or model from the app.
    if (Number(request.headers.get("content-length") ?? 0) > 2048) {
      return reply(413, "invalid");
    }
    const reader = request.body?.getReader();
    if (!reader) return reply(400, "invalid");
    const chunks: Uint8Array[] = [];
    let length = 0;
    try {
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        length += value.length;
        if (length > 2048) {
          await reader.cancel();
          return reply(413, "invalid");
        }
        chunks.push(value);
      }
    } finally {
      reader.releaseLock();
    }
    const bytes = new Uint8Array(length);
    let offset = 0;
    for (const c of chunks) {
      bytes.set(c, offset);
      offset += c.length;
    }
    let body;
    try {
      body = JSON.parse(new TextDecoder().decode(bytes));
    } catch {
      return reply(400, "invalid");
    }
    if (
      !body || Array.isArray(body) ||
      Object.keys(body).sort().join(",") !== "questionId,selectedAnswer,version"
    ) return reply(400, "invalid");
    if (body.version !== catalog.version) return reply(409, "update_required");
    const entry = catalog.entries.find((e) =>
      e.questionId === body.questionId &&
      e.selectedAnswer === body.selectedAnswer
    );
    if (!entry) return reply(422, "reference_only");
    if (!await d.reserve(user)) return reply(429, "daily_limit");
    const result = await d.select(entry) as {
      status?: unknown;
      cue_ids?: unknown;
    };
    if (
      !result || Array.isArray(result) ||
      Object.keys(result).sort().join(",") !== "cue_ids,status" ||
      !Array.isArray(result.cue_ids)
    ) return reply(503, "unavailable");
    if (
      result.status === "insufficient_reference" && result.cue_ids.length === 0
    ) return reply(200, "reference_only");
    if (
      result.status !== "selected" || result.cue_ids.length !== 2 ||
      new Set(result.cue_ids).size !== 2 ||
      result.cue_ids.some((id) => !entry.choices.some((c) => c.id === id))
    ) return reply(503, "unavailable");
    const quotes = result.cue_ids.map((id) =>
      entry.choices.find((c) => c.id === id)!.quote
    );
    return reply(200, "selected", {
      version: catalog.version,
      questionId: entry.questionId,
      selectedAnswer: entry.selectedAnswer,
      quotes,
    });
  } catch {
    return reply(503, "unavailable");
  } // No provider response, token or personal data in logs.
}
