import type { ReferenceCase } from "./reference.ts";
import { groundingFor } from "./grounding.ts";
import { systemPromptFor } from "./prompt.ts";

export const GROQ_ENDPOINT = "https://api.groq.com/openai/v1/chat/completions";
export const MODELS = ["openai/gpt-oss-20b", "openai/gpt-oss-120b"] as const;
export type Model = typeof MODELS[number];
export const PROMPT_VERSION = "abk-explanation-v14";
export interface Explanation {
  status: "explained" | "insufficient_reference";
  correct_answer: string;
  selected_answer: string;
  why_selected: string;
  why_correct: string;
  key_cues: string[];
  self_check: string;
}
export type FailureKind =
  | "configuration"
  | "budget"
  | "rate_limit"
  | "unavailable"
  | "invalid_output"
  | "timeout";
export class EvaluationFailure extends Error {
  constructor(readonly kind: FailureKind) {
    super(`Evaluation could not complete: ${kind}.`);
  }
}
export function makeRequest(c: ReferenceCase, model: Model = MODELS[0]) {
  if (
    !MODELS.includes(model) || c.options.length !== 4 ||
    !c.options.includes(c.selectedAnswer) ||
    !c.options.includes(c.correctAnswer) ||
    c.selectedAnswer === c.correctAnswer ||
    !c.referenceExplanation || !c.decisiveClue
  ) throw new EvaluationFailure("configuration");
  let grounding;
  try {
    grounding = groundingFor(c);
  } catch {
    throw new EvaluationFailure("configuration");
  }
  const request = {
    model,
    messages: [{ role: "system", content: systemPromptFor(c) }, {
      role: "user",
      content: JSON.stringify({
        question: c.questionText,
        options: c.options,
        selected_answer: c.selectedAnswer,
        correct_answer: c.correctAnswer,
        task_clue: c.decisiveClue,
        facts: [grounding.selected_media, grounding.reference_media].map((
          m,
        ) => ({
          media: m.media,
          definition: m.structure.replace(
            "Bagi kes ujian semasa yang menggunakan kelas berurutan sama lebar, bar kelas bersebelahan dirapatkan.",
            "Bagi kelas umur berurutan sama lebar, bar kelas dirapatkan pada setiap sisi.",
          ),
        })),
      }),
    }],
    temperature: 0.2,
    reasoning_effort: "low",
    max_completion_tokens: 1200,
    stream: false,
    response_format: {
      type: "json_schema",
      json_schema: {
        name: "abk_error_explanation",
        strict: true,
        schema: {
          type: "object",
          additionalProperties: false,
          properties: {
            status: {
              type: "string",
              enum: ["explained", "insufficient_reference"],
            },
            correct_answer: { type: "string", enum: [c.correctAnswer] },
            selected_answer: { type: "string", enum: [c.selectedAnswer] },
            why_selected: { type: "string" },
            why_correct: { type: "string" },
            key_cues: { type: "array", items: { type: "string" } },
            self_check: { type: "string" },
          },
          required: [
            "status",
            "correct_answer",
            "selected_answer",
            "why_selected",
            "why_correct",
            "key_cues",
            "self_check",
          ],
        },
      },
    },
  };
  if (new TextEncoder().encode(JSON.stringify(request)).length > 20000) {
    throw new EvaluationFailure("configuration");
  }
  return request;
}

export function validateExplanation(
  raw: unknown,
  c: ReferenceCase,
): Explanation {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) {
    throw new EvaluationFailure("invalid_output");
  }
  const v = raw as Record<string, unknown>;
  const keys = [
    "status",
    "correct_answer",
    "selected_answer",
    "why_selected",
    "why_correct",
    "key_cues",
    "self_check",
  ];
  if (
    Object.keys(v).length !== keys.length || keys.some((k) => !(k in v)) ||
    v.correct_answer !== c.correctAnswer ||
    v.selected_answer !== c.selectedAnswer ||
    !["explained", "insufficient_reference"].includes(v.status as string) ||
    !Array.isArray(v.key_cues) ||
    !["why_selected", "why_correct", "self_check"].every((k) =>
      typeof v[k] === "string"
    )
  ) {
    throw new EvaluationFailure("invalid_output");
  }
  if (v.status === "insufficient_reference") {
    if (
      v.why_selected !== "" || v.why_correct !== "" || v.self_check !== "" ||
      v.key_cues.length !== 0
    ) throw new EvaluationFailure("invalid_output");
  } else {
    const validText = (s: unknown, max: number) =>
      typeof s === "string" && s.trim().length > 0 && s.length <= max &&
      ![...s].some((ch) =>
        ch.charCodeAt(0) < 32 && ![9, 10, 13].includes(ch.charCodeAt(0))
      ) &&
      !/https?:\/\/|[\w.+-]+@[\w.-]+\.[a-z]{2,}/i.test(s);
    if (
      !validText(v.why_selected, 700) || !validText(v.why_correct, 700) ||
      !validText(v.self_check, 240) ||
      !(v.self_check as string).trim().endsWith("?") ||
      (v.self_check as string).split("?").length !== 2 ||
      /(?:anda memilih|pelajar memilih|pilihan ini dipilih) kerana/i.test(
        v.why_selected as string,
      ) ||
      v.key_cues.length < 2 || v.key_cues.length > 4 ||
      !v.key_cues.every((s) => validText(s, 180)) ||
      new Set(v.key_cues).size !== v.key_cues.length
    ) throw new EvaluationFailure("invalid_output");
  }
  return v as unknown as Explanation;
}

async function boundedJson(response: Response): Promise<unknown> {
  const reader = response.body?.getReader();
  if (!reader) throw new EvaluationFailure("invalid_output");
  let total = 0;
  const chunks: Uint8Array[] = [];
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > 32768) throw new EvaluationFailure("invalid_output");
      chunks.push(value);
    }
    const bytes = new Uint8Array(total);
    let offset = 0;
    for (const chunk of chunks) {
      bytes.set(chunk, offset);
      offset += chunk.length;
    }
    return JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(bytes));
  } catch {
    await reader.cancel().catch(() => {});
    throw new EvaluationFailure("invalid_output");
  } finally {
    reader.releaseLock();
  }
}

export interface Completion {
  explanation: Explanation;
  usage: {
    prompt_tokens: number;
    completion_tokens: number;
    total_tokens: number;
  } | null;
  latencyMs: number;
}

export type RejectedCandidate = Record<string, string | string[]>;

/** Bounded, redacted final fields for developer review only; never a usable explanation. */
export function reviewCandidate(
  raw: unknown,
  secret: string,
): RejectedCandidate {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return {};
  const value = raw as Record<string, unknown>;
  const clean = (text: string) =>
    (secret ? text.split(secret).join("[redacted]") : text)
      .replace(/gsk_[A-Za-z0-9_-]+/g, "[redacted]")
      .replace(/[\w.+-]+@[\w.-]+\.[a-z]{2,}/ig, "[redacted-contact]")
      .slice(0, 2000);
  const result: RejectedCandidate = {};
  for (
    const key of [
      "status",
      "correct_answer",
      "selected_answer",
      "why_selected",
      "why_correct",
      "self_check",
    ]
  ) {
    if (typeof value[key] === "string") {
      result[key] = clean(value[key] as string);
    }
  }
  if (Array.isArray(value.key_cues)) {
    result.key_cues = value.key_cues.slice(0, 8)
      .filter((v): v is string => typeof v === "string").map((v) =>
        clean(v).slice(0, 512)
      );
  }
  return result;
}

/** Internal, sequential evaluation only. No public endpoint or browser/mobile key. */
export class GroqEvaluator {
  #calls = 0;
  constructor(
    private readonly apiKey: string,
    readonly maxRequests: number,
    private readonly fetcher: typeof fetch = fetch,
    private readonly timeoutMs = 20000,
    private readonly onRejected?: (value: RejectedCandidate) => void,
  ) {
    if (
      !apiKey.trim() || /\s/.test(apiKey) || !Number.isInteger(maxRequests) ||
      maxRequests < 1 || maxRequests > 20
    ) {
      throw new EvaluationFailure("configuration");
    }
  }
  get calls() {
    return this.#calls;
  }
  async explain(
    c: ReferenceCase,
    model: Model = MODELS[0],
  ): Promise<Completion> {
    const body = JSON.stringify(makeRequest(c, model));
    if (this.#calls >= this.maxRequests) throw new EvaluationFailure("budget");
    this.#calls++; // Reserve before dispatch; failures still count and are never auto-retried.
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), this.timeoutMs);
    const start = performance.now();
    try {
      const response = await this.fetcher(GROQ_ENDPOINT, {
        method: "POST",
        headers: {
          "Authorization": `Bearer ${this.apiKey}`,
          "Content-Type": "application/json",
        },
        body,
        signal: controller.signal,
      });
      if (response.status !== 200) {
        if (response.status === 400) {
          // Provider-side JSON validation is an output rejection, not an outage.
          // Read at most the existing bound; never retain failed_generation or raw errors.
          const errorBody = await boundedJson(response).catch(() => null) as {
            error?: { code?: unknown };
          } | null;
          if (errorBody?.error?.code === "json_validate_failed") {
            throw new EvaluationFailure("invalid_output");
          }
        }
        await response.body?.cancel().catch(() => {});
        throw new EvaluationFailure(
          response.status === 429 ? "rate_limit" : "unavailable",
        );
      }
      const data = await boundedJson(response) as {
        choices?: Array<
          {
            finish_reason?: string;
            message?: { content?: unknown; refusal?: unknown };
          }
        >;
        usage?: Record<string, unknown>;
      };
      const choice = data?.choices?.[0];
      if (
        !choice || choice.finish_reason !== "stop" || choice.message?.refusal ||
        typeof choice.message?.content !== "string"
      ) {
        throw new EvaluationFailure("invalid_output");
      }
      const candidate: unknown = JSON.parse(choice.message.content);
      let explanation: Explanation;
      try {
        explanation = validateExplanation(candidate, c);
      } catch (error) {
        this.onRejected?.(reviewCandidate(candidate, this.apiKey));
        throw error;
      }
      const u = data.usage;
      const usage =
        u && ["prompt_tokens", "completion_tokens", "total_tokens"].every((k) =>
            typeof u[k] === "number" && Number.isSafeInteger(u[k]) &&
            (u[k] as number) >= 0
          )
          ? {
            prompt_tokens: u.prompt_tokens as number,
            completion_tokens: u.completion_tokens as number,
            total_tokens: u.total_tokens as number,
          }
          : null;
      // Normal completion returns validated final text only. The optional internal-review callback is explicitly tainted.
      return {
        explanation,
        usage,
        latencyMs: Math.round(performance.now() - start),
      };
    } catch (error) {
      if (controller.signal.aborted) throw new EvaluationFailure("timeout");
      if (error instanceof EvaluationFailure) throw error;
      throw new EvaluationFailure(
        error instanceof SyntaxError ? "invalid_output" : "unavailable",
      );
    } finally {
      clearTimeout(timeout);
    }
  }
}
