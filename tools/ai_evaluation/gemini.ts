import {
  EvaluationFailure,
  type Explanation,
  makeRequest,
  MODELS,
  type RejectedCandidate,
  reviewCandidate,
  validateExplanation,
} from "./groq.ts";
import type { ReferenceCase } from "./reference.ts";
import {
  type EvidenceSelection,
  makeEvidenceRequest,
  renderEvidenceSelection,
} from "./evidence_selection.ts";
import { reviewedSelfCheck } from "./reference_anchored.ts";
import { validateTeachingClaims } from "./teaching_claims.ts";
import {
  evidenceOptions,
  flattenStructuredExplanation,
  referenceBoundSources,
  structuredReviewProjection,
  validateReferenceBound,
} from "./reference_bound.ts";

export const GEMINI_MODELS = [
  "gemini-3.8-flash",
  "gemini-3.5-flash-lite",
] as const;
export type GeminiModel = typeof GEMINI_MODELS[number];
export const GEMINI_MODEL = GEMINI_MODELS[0];
export const GEMINI_ENDPOINT =
  "https://generativelanguage.googleapis.com/v1beta/interactions";
export const GEMINI_ADAPTER_VERSION = "abk-gemini-comparison-v7";
export type TeachingPolicy =
  | "baseline"
  | "teaching_claims_v1"
  | "reference_bound_v2"
  | "structured_reference_v3"
  | "evidence_selection_v1";
export type SelfCheckPolicy = "model_self_check" | "reviewed_self_check";

/** Same editorial messages, anchors, schema and local validator as the Groq comparison. */
export function makeGeminiRequest(
  c: ReferenceCase,
  model: GeminiModel = GEMINI_MODEL,
  policy: SelfCheckPolicy = "model_self_check",
  teachingPolicy: TeachingPolicy = "baseline",
) {
  if (
    !GEMINI_MODELS.includes(model) ||
    !["model_self_check", "reviewed_self_check"].includes(policy) ||
    ![
      "baseline",
      "teaching_claims_v1",
      "reference_bound_v2",
      "structured_reference_v3",
    ].includes(
      teachingPolicy,
    )
  ) {
    throw new EvaluationFailure("configuration");
  }
  const original = makeRequest(c, MODELS[1]);
  const structured = teachingPolicy === "structured_reference_v3";
  const bound = teachingPolicy === "reference_bound_v2" || structured;
  const sources = bound ? referenceBoundSources(c) : undefined;
  const options = bound ? evidenceOptions(c) : undefined;
  let input = original.messages[1].content;
  if (bound) {
    const { facts, ...rest } = JSON.parse(input);
    void facts;
    input = JSON.stringify({
      ...rest,
      response_sources: sources,
      evidence_options: options,
    });
  }
  const schema = structuredClone(original.response_format.json_schema.schema);
  const selfCheck = policy === "reviewed_self_check"
    ? reviewedSelfCheck(c)
    : undefined;
  if (selfCheck) {
    Object.assign(schema.properties.self_check, { enum: ["", selfCheck] });
  }
  if (options) {
    Object.assign(schema.properties.key_cues.items, { enum: options });
  }
  if (structured && sources) {
    for (const field of ["why_selected", "why_correct"] as const) {
      Object.assign(schema.properties[field], {
        type: "object",
        additionalProperties: false,
        properties: {
          definition: {
            type: "string",
            enum: ["", sources[field].required_prefix],
          },
          task_context: { type: "string" },
        },
        required: ["definition", "task_context"],
      });
    }
  }
  // Gemini 3.8 ignores temperature. Do not pretend sampling parameters are identical.
  return {
    model,
    system_instruction: original.messages[0].content +
      (selfCheck
        ? `\nSemakan kendiri telah ditetapkan daripada rujukan. Untuk status explained, salin self_check tepat seperti ini tanpa pindaan: ${
          JSON.stringify(selfCheck)
        }. Untuk insufficient_reference, kekalkan self_check kosong.`
        : "") +
      (bound && !structured
        ? "\nKontrak berpandu rujukan: why_selected MESTI bermula tepat dengan required_prefix bagi why_selected, diikuti satu ruang dan SATU ayat kaitan dengan tugasan. why_correct MESTI bermula tepat dengan required_prefix bagi why_correct, diikuti satu ruang dan SATU ayat padanan tugasan. Salin awalan tanpa menukar kata, tanda baca atau nama media; jangan tukar peranan dua medan. Media pilihan ialah jawapan yang tidak sepadan, media rujukan ialah jawapan ditetapkan. Selepas awalan, tulis hanya ayat kaitan yang menggunakan maklumat soalan. Jangan ulang takrif atau menambah sifat teknikal media. key_cues: pilih tepat DUA petikan bermakna daripada evidence_options dan salin tepat tanpa parafrasa atau tanda baca tambahan. Ini petikan soalan, bukan ramalan niat pelajar. Bagi perbandingan garis kompaun dengan garis memesong, ayat kaitan pilihan mesti mengakui garis kompaun juga boleh melintasi sifar, kemudian menerangkan penekanan tugasan relatif sifar; jangan jadikan data positif/negatif sahaja sebagai sebab penolakan."
        : "") +
      (structured
        ? "\nKontrak berstruktur: why_selected dan why_correct masing-masing ialah OBJEK dengan tepat dua medan: definition dan task_context. definition dipilih tepat daripada required_prefix bagi peranan medan itu, tanpa pindaan. Jangan gabungkan definition dan task_context ke dalam satu rentetan. task_context ialah SATU ayat ringkas kaitan tugasan. Bagi why_selected, jelaskan mengapa struktur media pilihan TIDAK sepadan dengan kehendak khusus soalan. Bagi why_correct, jelaskan mengapa struktur media rujukan sepadan. Jangan tukar peranan dua media atau mengulang takrif dalam task_context. key_cues ialah tepat dua petikan daripada evidence_options, disalin tepat. Jika insufficient_reference, definition dan task_context kedua-dua objek kosong, self_check kosong dan key_cues kosong. Bagi garis kompaun berbanding memesong, akui kompaun boleh melintasi sifar; bezanya penekanan tugasan terhadap aras sifar, bukan kebolehan menunjukkan positif/negatif."
        : ""),
    input,
    response_format: {
      type: "text",
      mime_type: "application/json",
      schema,
    },
    generation_config: {
      thinking_level: "low",
      thinking_summaries: "none",
      max_output_tokens: 1200,
      ...(model === "gemini-3.5-flash-lite"
        ? { temperature: original.temperature }
        : {}),
    },
    store: false,
    stream: false,
    service_tier: "standard",
  };
}

export function makeGeminiEvidenceRequest(
  c: ReferenceCase,
  model: GeminiModel = "gemini-3.5-flash-lite",
) {
  if (!GEMINI_MODELS.includes(model)) {
    throw new EvaluationFailure("configuration");
  }
  return makeEvidenceRequest(c, model);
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
    for (const part of chunks) {
      bytes.set(part, offset);
      offset += part.length;
    }
    return JSON.parse(new TextDecoder().decode(bytes));
  } finally {
    await reader.cancel().catch(() => {});
  }
}

export interface GeminiCompletion {
  explanation: Explanation;
  nativeExplanation?: unknown;
  nativeSelection?: EvidenceSelection;
  latencyMs: number;
  usage: {
    total_input_tokens: number;
    total_output_tokens: number;
    total_thought_tokens: number;
    total_tokens: number;
  } | null;
}

export interface GeminiQuotaDiagnostic {
  httpStatus: number;
  status: "RESOURCE_EXHAUSTED" | "unknown";
  retryAfterSeconds?: number;
  violations: Array<
    {
      metric: string;
      id?: string;
      value?: string;
      model?: string;
      location?: string;
    }
  >;
}

/** Quota identifiers/limits only. Never return provider messages, links, credentials or raw details. */
function quotaDiagnostic(
  body: unknown,
  response: Response,
  model: GeminiModel,
  secret: string,
): GeminiQuotaDiagnostic {
  const value = body as {
    error?: {
      status?: unknown;
      details?: Array<{ violations?: Array<Record<string, unknown>> }>;
    };
  } | null;
  const diagnostic: GeminiQuotaDiagnostic = {
    httpStatus: response.status,
    status: value?.error?.status === "RESOURCE_EXHAUSTED"
      ? "RESOURCE_EXHAUSTED"
      : "unknown",
    violations: [],
  };
  const retry = response.headers.get("retry-after");
  if (retry && /^\d{1,6}$/.test(retry)) {
    diagnostic.retryAfterSeconds = Number(retry);
  }
  if (!Array.isArray(value?.error?.details)) return diagnostic;
  for (const detail of value.error.details) {
    if (
      !detail || typeof detail !== "object" || !Array.isArray(detail.violations)
    ) continue;
    for (const v of detail.violations.slice(0, 10)) {
      if (!v || typeof v !== "object") continue;
      if (
        typeof v.quotaMetric !== "string" ||
        !/^generativelanguage\.googleapis\.com\/[A-Za-z0-9_/.:-]{1,160}$/.test(
          v.quotaMetric,
        )
      ) continue;
      if (v.quotaMetric.includes(secret) || /AIza|AQ\./.test(v.quotaMetric)) {
        continue;
      }
      const item: GeminiQuotaDiagnostic["violations"][number] = {
        metric: v.quotaMetric,
      };
      if (
        typeof v.quotaId === "string" &&
        /^[A-Za-z][A-Za-z0-9_-]{0,159}$/.test(v.quotaId) &&
        !v.quotaId.includes(secret) && !v.quotaId.includes("AIza")
      ) item.id = v.quotaId;
      if (typeof v.quotaValue === "string" && /^\d{1,12}$/.test(v.quotaValue)) {
        item.value = v.quotaValue;
      }
      const dimensions = v.quotaDimensions as {
        model?: unknown;
        location?: unknown;
      } | undefined;
      if (dimensions?.model === model) item.model = model;
      if (
        typeof dimensions?.location === "string" &&
        /^[a-z0-9-]{1,32}$/.test(dimensions.location)
      ) item.location = dimensions.location;
      diagnostic.violations.push(item);
      if (diagnostic.violations.length === 10) return diagnostic;
    }
  }
  return diagnostic;
}

/** Developer-only: fixed host/model, no tools, no paid fallback, no automatic retry. */
export class GeminiEvaluator {
  #calls = 0;
  constructor(
    private readonly apiKey: string,
    readonly maxRequests: number,
    private readonly fetcher: typeof fetch = fetch,
    private readonly timeoutMs = 20000,
    private readonly onRejected?: (value: RejectedCandidate) => void,
    private readonly model: GeminiModel = GEMINI_MODEL,
    private readonly onQuotaDiagnostic?: (value: GeminiQuotaDiagnostic) => void,
    private readonly selfCheckPolicy: SelfCheckPolicy = "model_self_check",
    private readonly teachingPolicy: TeachingPolicy = "baseline",
  ) {
    if (
      apiKey.length < 20 || apiKey.length > 512 || /\s/.test(apiKey) ||
      !Number.isInteger(maxRequests) || maxRequests < 1 || maxRequests > 20 ||
      !GEMINI_MODELS.includes(model) ||
      !["model_self_check", "reviewed_self_check"].includes(selfCheckPolicy) ||
      ![
        "baseline",
        "teaching_claims_v1",
        "reference_bound_v2",
        "structured_reference_v3",
        "evidence_selection_v1",
      ].includes(
        teachingPolicy,
      )
    ) throw new EvaluationFailure("configuration");
  }
  get calls() {
    return this.#calls;
  }
  async explain(c: ReferenceCase): Promise<GeminiCompletion> {
    const body = JSON.stringify(
      this.teachingPolicy === "evidence_selection_v1"
        ? makeGeminiEvidenceRequest(c, this.model)
        : makeGeminiRequest(
          c,
          this.model,
          this.selfCheckPolicy,
          this.teachingPolicy,
        ),
    );
    if (new TextEncoder().encode(body).length > 20000) {
      throw new EvaluationFailure("configuration");
    }
    if (this.#calls >= this.maxRequests) throw new EvaluationFailure("budget");
    this.#calls++;
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), this.timeoutMs);
    const started = performance.now();
    try {
      const response = await this.fetcher(GEMINI_ENDPOINT, {
        method: "POST",
        headers: {
          "x-goog-api-key": this.apiKey,
          "Content-Type": "application/json",
        },
        body,
        signal: controller.signal,
      });
      if (response.status !== 200) {
        if (response.status === 429) {
          const error = await boundedJson(response).catch(() => null);
          this.onQuotaDiagnostic?.(
            quotaDiagnostic(error, response, this.model, this.apiKey),
          );
        } else await response.body?.cancel().catch(() => {});
        throw new EvaluationFailure(
          response.status === 429 ? "rate_limit" : "unavailable",
        );
      }
      const data = await boundedJson(response) as {
        status?: unknown;
        model?: unknown;
        steps?: Array<
          {
            type?: unknown;
            content?: Array<{ type?: unknown; text?: unknown }>;
          }
        >;
        usage?: Record<string, unknown>;
      };
      if (
        !data || data.status !== "completed" ||
        (data.model !== undefined && data.model !== this.model &&
          data.model !== `models/${this.model}`) ||
        !Array.isArray(data.steps) || data.steps.length === 0 ||
        data.steps.some((s) =>
          !["thought", "model_output"].includes(s.type as string)
        )
      ) throw new EvaluationFailure("invalid_output");
      const final = data.steps.at(-1);
      if (
        final?.type !== "model_output" || !Array.isArray(final.content) ||
        final.content.length === 0 ||
        final.content.some((part) =>
          part.type !== "text" || typeof part.text !== "string"
        )
      ) throw new EvaluationFailure("invalid_output");
      const text = final.content.map((part) => part.text).join("");
      const candidate: unknown = JSON.parse(text);
      let explanation: Explanation;
      try {
        if (
          text.includes(this.apiKey) ||
          /(?:AIza|AQ\.)[A-Za-z0-9._-]{20,}/.test(text)
        ) {
          throw new EvaluationFailure("invalid_output");
        }
        explanation = this.teachingPolicy === "evidence_selection_v1"
          ? renderEvidenceSelection(candidate, c).explanation
          : this.teachingPolicy === "structured_reference_v3"
          ? flattenStructuredExplanation(candidate, c)
          : validateExplanation(candidate, c);
        if (this.teachingPolicy === "teaching_claims_v1") {
          validateTeachingClaims(explanation, c);
        }
        if (this.teachingPolicy === "reference_bound_v2") {
          validateReferenceBound(explanation, c);
        }
        if (
          this.selfCheckPolicy === "reviewed_self_check" &&
          explanation.status === "explained" &&
          explanation.self_check !== reviewedSelfCheck(c)
        ) {
          throw new EvaluationFailure("invalid_output");
        }
      } catch (e) {
        // The selection protocol never accepts or retains arbitrary generated prose.
        if (this.teachingPolicy === "evidence_selection_v1") throw e;
        const redacted = reviewCandidate(
          this.teachingPolicy === "structured_reference_v3"
            ? structuredReviewProjection(candidate)
            : candidate,
          this.apiKey,
        );
        const clean = (s: string) =>
          s.replace(/(?:AIza|AQ\.)[A-Za-z0-9._-]{20,}/g, "[redacted]");
        this.onRejected?.(
          Object.fromEntries(
            Object.entries(redacted).map((
              [k, v],
            ) => [k, Array.isArray(v) ? v.map(clean) : clean(v)]),
          ),
        );
        throw e;
      }
      const u = data.usage;
      const names = [
        "total_input_tokens",
        "total_output_tokens",
        "total_thought_tokens",
        "total_tokens",
      ] as const;
      const usage = u && names.every((k) =>
          typeof u[k] === "number" && Number.isSafeInteger(u[k]) &&
          (u[k] as number) >= 0
        )
        ? {
          total_input_tokens: u.total_input_tokens as number,
          total_output_tokens: u.total_output_tokens as number,
          total_thought_tokens: u.total_thought_tokens as number,
          total_tokens: u.total_tokens as number,
        }
        : null;
      return {
        explanation,
        ...(this.teachingPolicy === "structured_reference_v3"
          ? { nativeExplanation: candidate }
          : {}),
        ...(this.teachingPolicy === "evidence_selection_v1"
          ? { nativeSelection: candidate as EvidenceSelection }
          : {}),
        usage,
        latencyMs: Math.round(performance.now() - started),
      };
    } catch (e) {
      if (controller.signal.aborted) throw new EvaluationFailure("timeout");
      if (e instanceof EvaluationFailure) throw e;
      throw new EvaluationFailure(
        e instanceof SyntaxError ? "invalid_output" : "unavailable",
      );
    } finally {
      clearTimeout(timeout);
    }
  }
}
