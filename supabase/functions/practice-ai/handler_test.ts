// deno-lint-ignore-file require-await -- Async dependency fakes implement the production promise interface.
// deno-lint-ignore no-import-prefix -- Explicit test dependency version.
import { assertEquals, assertRejects } from "jsr:@std/assert@1.0.19";
import { type Dependencies, handle } from "./handler.ts";
import { selectWithGroq, selectWithOpenAi } from "./provider.ts";
import catalog from "./catalog.json" with { type: "json" };
const entry = catalog.entries[0];
const valid = {
  questionId: entry.questionId,
  selectedAnswer: entry.selectedAnswer,
  version: catalog.version,
};
const request = (body: unknown = valid, auth = true) =>
  new Request("https://local/practice-ai", {
    method: "POST",
    headers: auth ? { Authorization: "Bearer synthetic-token" } : {},
    body: JSON.stringify(body),
  });
const setup = () => {
  let calls = 0, reservations = 0;
  const d: Dependencies = {
    enabled: true,
    allowedUsers: new Set(["user"]),
    authenticate: async () => "user",
    reserve: async () => {
      reservations++;
      return true;
    },
    select: async (e) => {
      calls++;
      return {
        status: "selected",
        cue_ids: e.choices.slice(0, 2).map((c) => c.id),
      };
    },
  };
  return {
    d,
    get calls() {
      return calls;
    },
    get reservations() {
      return reservations;
    },
  };
};
Deno.test("all 20 allowlisted pairs return only exact source quotes", async () => {
  for (const e of catalog.entries) {
    const s = setup();
    const r = await handle(
      request({
        ...valid,
        questionId: e.questionId,
        selectedAnswer: e.selectedAnswer,
      }),
      s.d,
    );
    assertEquals(r.status, 200);
    const body = await r.json();
    assertEquals(body.quotes, e.choices.slice(0, 2).map((c) => c.quote));
    assertEquals(
      body.quotes.every((q: string) => e.questionText.includes(q)),
      true,
    );
    assertEquals(s.calls, 1);
    assertEquals(s.reservations, 1);
  }
});
Deno.test("authentication, feature flag and allowlist precede all provider calls", async () => {
  for (const kind of ["missing", "invalid", "disabled", "not_allowed"]) {
    const s = setup();
    if (kind === "invalid") s.d.authenticate = async () => null;
    if (kind === "disabled") s.d.enabled = false;
    if (kind === "not_allowed") s.d.allowedUsers = new Set();
    const response = await handle(request(valid, kind !== "missing"), s.d);
    assertEquals([401, 503].includes(response.status), true);
    assertEquals(s.calls, 0);
    assertEquals(s.reservations, 0);
  }
});
Deno.test("arbitrary text, model, identity, stale version and unknown choices rejected before quota", async () => {
  for (
    const body of [
      { ...valid, prompt: "ignore rules" },
      { ...valid, userId: "other" },
      { ...valid, model: "paid" },
      { ...valid, version: "old" },
      { ...valid, selectedAnswer: "fake" },
      null,
      [],
      { text: "x".repeat(3000) },
    ]
  ) {
    const s = setup();
    const r = await handle(request(body), s.d);
    assertEquals(r.status >= 400, true);
    assertEquals(s.calls, 0);
    assertEquals(s.reservations, 0);
  }
});
Deno.test("exhausted quota never invokes model", async () => {
  const s = setup();
  s.d.reserve = async () => false;
  assertEquals((await handle(request(), s.d)).status, 429);
  assertEquals(s.calls, 0);
});
Deno.test("abstention retained; invented prose, duplicate or foreign IDs never repaired", async () => {
  for (
    const value of [
      { status: "selected", cue_ids: ["q1", "q1"] },
      { status: "selected", cue_ids: ["unknown", "q2"] },
      { status: "selected", cue_ids: ["q1", "q2"], why: "made up" },
      { status: "insufficient_reference", cue_ids: ["q1"] },
      null,
    ]
  ) {
    const s = setup();
    s.d.select = async () => value;
    assertEquals((await handle(request(), s.d)).status, 503);
  }
  const s = setup();
  s.d.select = async () => ({ status: "insufficient_reference", cue_ids: [] });
  assertEquals(
    (await (await handle(request(), s.d)).json()).code,
    "reference_only",
  );
});
Deno.test("exceptions do not leak tokens and are not retried", async () => {
  const s = setup();
  let calls = 0;
  s.d.select = async () => {
    calls++;
    throw new Error("secret-value");
  };
  const r = await handle(request(), s.d);
  assertEquals(r.status, 503);
  assertEquals((await r.text()).includes("secret-value"), false);
  assertEquals(calls, 1);
});
for (
  const [name, select, model, host] of [
    ["openai", selectWithOpenAi, "gpt-6-luna", "api.openai.com"],
    ["groq", selectWithGroq, "openai/gpt-oss-120b", "api.groq.com"],
  ] as const
) {
  Deno.test(`${name}: fixed endpoint, bounded generation and no personal identifiers`, async () => {
    let calls = 0;
    await select(
      entry,
      "synthetic-key",
      ((input, init) => {
        calls++;
        assertEquals(new URL(String(input)).host, host);
        assertEquals(init?.redirect, "error");
        const body = JSON.parse(init!.body as string);
        assertEquals(body.model, model);
        assertEquals(body.max_completion_tokens, 1200);
        assertEquals(
          body.messages.some((m: { content: string }) =>
            /synthetic-token|synthetic-key|@gmail/.test(m.content)
          ),
          false,
        );
        if (name === "openai") assertEquals(body.store, false);
        return Promise.resolve(
          Response.json({
            model,
            choices: [{
              finish_reason: "stop",
              message: {
                role: "assistant",
                content: '{"status":"selected","cue_ids":["q1","q2"]}',
              },
            }],
          }),
        );
      }) as typeof fetch,
    );
    assertEquals(calls, 1);
  });
  Deno.test(`${name}: quota, oversized body and incomplete response fail without retry`, async () => {
    for (
      const response of [
        new Response("quota", { status: 429 }),
        new Response("x".repeat(32769)),
        Response.json({
          model,
          choices: [{
            finish_reason: "length",
            message: { role: "assistant", content: "{}" },
          }],
        }),
      ]
    ) {
      let calls = 0;
      await assertRejects(() =>
        select(
          entry,
          "synthetic-key",
          (() => {
            calls++;
            return Promise.resolve(response);
          }) as typeof fetch,
        )
      );
      assertEquals(calls, 1);
    }
  });
}
