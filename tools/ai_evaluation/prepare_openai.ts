import { evidenceChoices, makeEvidenceRequest } from "./evidence_selection.ts";
import type { ReferenceCase } from "./reference.ts";

// Offline preparation only. No credentials, network or deployment permissions.
const baselinePath = "build/release-checks/gemini-abk-evidence-v1/cases.json";
const baseline = await Deno.readTextFile(baselinePath);
const cases = JSON.parse(baseline) as ReferenceCase[];
if (cases.length !== 60 || new Set(cases.map((c) => c.id)).size !== 60) {
  throw new Error("Expected the unchanged 60-case comparison baseline.");
}
const model = "gpt-6-luna";
const requests = cases.map((c) => {
  const source = makeEvidenceRequest(c, model);
  return {
    id: c.id,
    choices: evidenceChoices(c),
    body: {
      model,
      store: false,
      reasoning_effort: "low",
      max_completion_tokens: 1200,
      stream: false,
      messages: [
        { role: "system", content: source.system_instruction },
        { role: "user", content: source.input },
      ],
      response_format: {
        type: "json_schema",
        json_schema: {
          name: "evidence",
          strict: true,
          schema: source.response_format.schema,
        },
      },
    },
  };
});
const digest = await crypto.subtle.digest(
  "SHA-256",
  new TextEncoder().encode(baseline),
);
const baselineSha256 = Array.from(
  new Uint8Array(digest),
  (b) => b.toString(16).padStart(2, "0"),
).join("");
const output = "build/release-checks/openai-abk-evidence-v1-preparation";
await Deno.mkdir(output, { recursive: true });
await Deno.writeTextFile(
  `${output}/requests.json`,
  JSON.stringify(requests, null, 2) + "\n",
);
await Deno.writeTextFile(
  `${output}/plan.json`,
  JSON.stringify(
    {
      status: "prepared_not_executed",
      provider: "openai",
      model,
      baselinePath,
      baselineSha256,
      cases: requests.length,
      maximumRequests: 60,
      automaticRetries: 0,
      approvedInitialBudgetUsd: 5,
      realApiCalls: 0,
      activationAllowed: false,
      prerequisites: [
        "Authenticated API access",
        "Verified pricing and cost guard before dispatch",
      ],
      review:
        "Review selected evidence for all 60 cases; schema validity alone is not a quality pass.",
      scope:
        "AI selects evidence; factual explanations remain reference-based. No new-question generation.",
    },
    null,
    2,
  ) + "\n",
);
console.log(
  `Prepared ${requests.length} requests; zero API calls; baseline ${baselineSha256}.`,
);
