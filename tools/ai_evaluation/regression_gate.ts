export interface ReviewedCase {
  caseId: string;
  decision: "acceptable" | "needs_revision";
  outcome?: string;
}

/** Internal evaluation gate; human teaching judgments remain separate from schema checks. */
export function regressionGate(
  baseline: ReviewedCase[],
  candidate: ReviewedCase[],
) {
  const oldIds = new Set(baseline.map((r) => r.caseId));
  const current = new Map(candidate.map((r) => [r.caseId, r]));
  const validDecision = (r: ReviewedCase) =>
    ["acceptable", "needs_revision"].includes(r.decision);
  const comparisonComplete = baseline.length > 0 &&
    oldIds.size === baseline.length && current.size === candidate.length &&
    candidate.length === baseline.length &&
    candidate.every((r) => oldIds.has(r.caseId) && validDecision(r)) &&
    baseline.every(validDecision);
  const accepted = (r: ReviewedCase | undefined) =>
    r?.decision === "acceptable" && r.outcome === "structured_output";
  const previouslyPassed = baseline.filter((r) => r.decision === "acceptable");
  const regressions = previouslyPassed.filter((r) =>
    !accepted(current.get(r.caseId))
  ).map((r) => r.caseId);
  const remainingProblems = baseline.filter((r) =>
    !accepted(current.get(r.caseId))
  ).map((r) => r.caseId);
  const noRegression = comparisonComplete && regressions.length === 0;
  const allCasesPassed = comparisonComplete && remainingProblems.length === 0;
  return {
    comparisonComplete,
    baselinePassCount: previouslyPassed.length,
    retainedPassCount: previouslyPassed.length - regressions.length,
    regressions,
    remainingProblems,
    noRegression,
    allCasesPassed,
    evaluationPassed: noRegression && allCasesPassed,
    teacherApproval: "pending" as const,
    appReleaseApproved: false as const,
  };
}
