import {
  EvaluationFailure,
  GroqEvaluator,
  MODELS,
  PROMPT_VERSION,
} from "./groq.ts";
import type { RejectedCandidate } from "./groq.ts";
import { loadCases } from "./reference.ts";
import { GROUNDING_VERSION } from "./grounding.ts";

const REQUEST_INTERVAL_MS = 40000;

export function options(args: string[]) {
  if (
    args.some((a) =>
      !/^(--live|--confirm-free-plan|--limit=\d+|--model=(20b|120b)|--case=abk-eval-\d{2})$/
        .test(a)
    ) ||
    new Set(args.map((a) => a.split("=")[0])).size !== args.length
  ) throw new EvaluationFailure("configuration");
  const limit = Number(
    args.find((a) => a.startsWith("--limit="))?.split("=")[1] ?? "1",
  );
  if (!Number.isInteger(limit) || limit < 1 || limit > 20) {
    throw new EvaluationFailure("configuration");
  }
  return {
    live: args.includes("--live"),
    freePlanConfirmed: args.includes("--confirm-free-plan"),
    limit,
    model: args.includes("--model=120b") ? MODELS[1] : MODELS[0],
    firstCase: args.find((a) => a.startsWith("--case="))?.split("=")[1],
  };
}

export async function main(args: string[]) {
  const config = options(args);
  const all = await loadCases();
  const start = config.firstCase
    ? all.findIndex((c) => c.id === config.firstCase)
    : 0;
  if (start < 0 || start + config.limit > all.length) {
    throw new EvaluationFailure("configuration");
  }
  const cases = all.slice(start, start + config.limit);
  if (!config.live) {
    console.log(JSON.stringify(
      {
        mode: "preview",
        promptVersion: PROMPT_VERSION,
        apiCalls: 0,
        model: config.model,
        availableCases: all.length,
        concepts: [...new Set(all.map((c) => c.conceptId))],
        selectedCases: cases.map((c) => ({
          id: c.id,
          questionId: c.questionId,
          concept: c.conceptTitle,
          selectedAnswer: c.selectedAnswer,
          referenceAnswer: c.correctAnswer,
          reviewFocus: c.reviewFocus,
        })),
        next:
          "Complete Groq Free registration; use the live task with --confirm-free-plan only after the account plan is checked.",
      },
      null,
      2,
    ));
    return;
  }
  // Operator acknowledgement, not automatic billing-plan verification. No paid fallback exists.
  if (!config.freePlanConfirmed) throw new EvaluationFailure("configuration");
  const key = Deno.env.get("GROQ_API_KEY") ?? "";
  let rejectedCandidate: RejectedCandidate | undefined;
  const provider = new GroqEvaluator(
    key,
    config.limit,
    fetch,
    20000,
    (value) => {
      rejectedCandidate = value;
    },
  );
  const runId = new Date().toISOString().replace(/[:.]/g, "-") + "-" +
    crypto.randomUUID().slice(0, 8);
  const directory = new URL(
    `../../build/ai-evaluation/${runId}/`,
    import.meta.url,
  );
  await Deno.mkdir(directory, { recursive: true });
  const report: Record<string, unknown> = {
    runId,
    provider: "Groq",
    model: config.model,
    promptVersion: PROMPT_VERSION,
    groundingVersion: GROUNDING_VERSION,
    requestIntervalMs: REQUEST_INTERVAL_MS,
    data: "synthetic bank-answer pairs; no learner account data",
    freePlanAcknowledged: true,
    modelRequestsAllowed: config.limit,
    modelRequestsAttempted: 0,
    status: "running",
    humanReview: "pending; schema validity is not a content-quality pass",
    results: [],
  };
  const results = report.results as Record<string, unknown>[];
  const save = async () => {
    await Deno.writeTextFile(
      new URL("report.json", directory),
      JSON.stringify(report, null, 2) + "\n",
    );
    await Deno.writeTextFile(
      new URL("review.csv", directory),
      "case_id,question_id,outcome,reference_accuracy,no_invented_claims,malay_quality,helpfulness,overall_pass,reviewer_notes\n" +
        results.map((r) => `${r.caseId},${r.questionId},${r.outcome},,,,,,`)
          .join("\n") +
        "\n",
    );
  };
  await save();
  for (const [i, c] of cases.entries()) {
    if (i > 0) {
      await new Promise((resolve) => setTimeout(resolve, REQUEST_INTERVAL_MS));
    }
    rejectedCandidate = undefined;
    report.modelRequestsAttempted = provider.calls + 1;
    await save(); // An interrupted/failed dispatch stays counted, rather than being silently retried.
    try {
      const completion = await provider.explain(c, config.model);
      results.push({
        caseId: c.id,
        questionId: c.questionId,
        concept: c.conceptTitle,
        selectedAnswer: c.selectedAnswer,
        referenceAnswer: c.correctAnswer,
        referenceExplanation: c.referenceExplanation,
        decisiveClue: c.decisiveClue,
        reviewFocus: c.reviewFocus,
        outcome: completion.explanation.status === "explained"
          ? "structured_output"
          : "withheld",
        ...completion,
        humanReview: "pending",
      });
      console.log(
        `${c.id}: ${completion.explanation.status}; human review pending.`,
      );
    } catch (error) {
      const kind = error instanceof EvaluationFailure
        ? error.kind
        : "unavailable";
      results.push({
        caseId: c.id,
        questionId: c.questionId,
        concept: c.conceptTitle,
        selectedAnswer: c.selectedAnswer,
        referenceAnswer: c.correctAnswer,
        referenceExplanation: c.referenceExplanation,
        decisiveClue: c.decisiveClue,
        reviewFocus: c.reviewFocus,
        outcome: kind === "invalid_output" ? "rejected" : "failed",
        failure: kind,
        ...(rejectedCandidate
          ? { rejectedCandidate, notForLearners: true }
          : {}),
        humanReview: "pending",
      });
      if (kind === "invalid_output") {
        await save();
        console.log(
          `${c.id}: rejected by output guard; internal review only, no retry.`,
        );
        continue;
      }
      report.status = "stopped";
      report.failure = kind;
      await save();
      console.log(`Stopped: ${kind}. No automatic retry or provider fallback.`);
      throw new EvaluationFailure(kind);
    }
    await save();
  }
  report.status = "awaiting_human_review";
  await save();
  console.log(
    `Evaluation saved in build/ai-evaluation/${runId}/. No result has been published to the app.`,
  );
}

if (import.meta.main) {
  try {
    await main(Deno.args);
  } catch (error) {
    // Never print raw provider exceptions, request headers or environment secrets.
    console.error(
      `Evaluation not completed: ${
        error instanceof EvaluationFailure ? error.kind : "configuration"
      }.`,
    );
    Deno.exitCode = 1;
  }
}
