# Runs the 20-case OpenAI evidence evaluation with a key typed by the owner.
# The key is entered with hidden input, exists only in this process's
# environment while deno runs, and is removed afterwards. Nothing is saved.
$ErrorActionPreference = 'Stop'
Set-Location (Resolve-Path "$PSScriptRoot/../..")
deno run --allow-read --allow-write=build/release-checks/openai-abk-evidence-v2 tools/ai_evaluation/run_openai_evidence_v2.ts
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
$secure = Read-Host -AsSecureString 'Tampal kunci OpenAI (tidak dipaparkan)'
$plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR(
  [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
try {
  $env:OPENAI_API_KEY = $plain
  deno run --allow-read --allow-write=build/release-checks/openai-abk-evidence-v2 `
    --allow-env=OPENAI_API_KEY --allow-net=api.openai.com `
    tools/ai_evaluation/run_openai_evidence_v2.ts --live
} finally {
  Remove-Item Env:OPENAI_API_KEY -ErrorAction SilentlyContinue
  $plain = $null
}
