[CmdletBinding()]
param(
    [switch]$ConfirmFreePlan,
    [ValidateRange(1,20)][int]$Limit = 1,
    [ValidateSet('20b','120b')][string]$Model = '20b'
)

$ErrorActionPreference = 'Stop'
if (-not $ConfirmFreePlan) {
    throw 'Check Groq Billing is on Free, then supply -ConfirmFreePlan.'
}
$evaluationRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$groqSecretInput = Read-Host 'Groq API key (hidden; never pasted into chat)' -AsSecureString
$groqSecretPointer = [IntPtr]::Zero
$previousGroqValue = [Environment]::GetEnvironmentVariable('GROQ_API_KEY','Process')
$evaluationExit = 1
try {
    $groqSecretPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($groqSecretInput)
    [Environment]::SetEnvironmentVariable('GROQ_API_KEY', [Runtime.InteropServices.Marshal]::PtrToStringBSTR($groqSecretPointer), 'Process')
    Push-Location -LiteralPath $evaluationRoot
    try {
        & deno task --config tools/ai_evaluation/deno.json live --confirm-free-plan "--limit=$Limit" "--model=$Model"
        $evaluationExit = $LASTEXITCODE
    } finally { Pop-Location }
} finally {
    [Environment]::SetEnvironmentVariable('GROQ_API_KEY',$previousGroqValue,'Process')
    if ($groqSecretPointer -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($groqSecretPointer)
    }
    $groqSecretInput.Dispose()
}
exit $evaluationExit
