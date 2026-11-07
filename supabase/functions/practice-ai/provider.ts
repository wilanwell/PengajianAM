import catalog from "./catalog.json" with { type: "json" };
export function selectWithGroq(
  entry: typeof catalog.entries[number],
  key: string,
  fetcher: typeof fetch = fetch,
): Promise<unknown> {
  return selectEvidence(entry, key, "groq", fetcher);
}
export function selectWithOpenAi(
  entry: typeof catalog.entries[number],
  key: string,
  fetcher: typeof fetch = fetch,
): Promise<unknown> {
  return selectEvidence(entry, key, "openai", fetcher);
}
async function selectEvidence(
  entry: typeof catalog.entries[number],
  key: string,
  provider: "groq" | "openai",
  fetcher: typeof fetch,
): Promise<unknown> {
  const model = provider === "openai" ? "gpt-6-luna" : "openai/gpt-oss-120b";
  const endpoint = provider === "openai"
    ? "https://api.openai.com/v1/chat/completions"
    : "https://api.groq.com/openai/v1/chat/completions";
  const response = await fetcher(endpoint, {
    method: "POST",
    redirect: "error",
    signal: AbortSignal.timeout(12000),
    headers: {
      Authorization: `Bearer ${key}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      model,
      ...(provider === "groq" ? { temperature: 0.2 } : { store: false }),
      reasoning_effort: "low",
      max_completion_tokens: 1200,
      stream: false,
      messages: [{ role: "system", content: entry.system }, {
        role: "user",
        content: entry.input,
      }],
      response_format: {
        type: "json_schema",
        json_schema: { name: "evidence", strict: true, schema: entry.schema },
      },
    }),
  });
  if (!response.ok) {
    await response.body?.cancel();
    throw new Error("Provider unavailable");
  }
  const reader = response.body?.getReader();
  if (!reader) throw new Error("Empty response");
  const chunks: Uint8Array[] = [];
  let size = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.length;
      if (size > 32768) {
        await reader.cancel();
        throw new Error("Oversized response");
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  const bytes = new Uint8Array(size);
  let offset = 0;
  for (const c of chunks) {
    bytes.set(c, offset);
    offset += c.length;
  }
  const data = JSON.parse(new TextDecoder().decode(bytes));
  if (
    data.model !== model || data.choices?.length !== 1 ||
    data.choices[0].finish_reason !== "stop" ||
    data.choices[0].message?.role !== "assistant" ||
    data.choices[0].message?.tool_calls
  ) throw new Error("Incomplete response");
  return JSON.parse(data.choices[0].message.content);
}
