$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$outputDirectory = Join-Path $projectRoot 'build/supabase-dashboard'
New-Item -ItemType Directory -Path $outputDirectory -Force | Out-Null
$cleanupSource = Get-Content -LiteralPath (Join-Path $projectRoot 'supabase/functions/_shared/profile-photo-cleanup.ts') -Raw
$keySource = Get-Content -LiteralPath (Join-Path $projectRoot 'supabase/functions/_shared/project-key.ts') -Raw
foreach ($functionName in @('delete-account', 'profile-photo-cleanup', 'profile-photo-upload')) {
  $entrySource = Get-Content -LiteralPath (Join-Path $projectRoot "supabase/functions/$functionName/index.ts") -Raw
  $entrySource = $entrySource -replace '(?m)^import .* from ''\.\./_shared/[^'']+''\r?\n', ''
  $helpers = if ($functionName -eq 'delete-account') { $cleanupSource } elseif ($functionName -eq 'profile-photo-cleanup') { "$cleanupSource`n$keySource" } else { $keySource }
  [System.IO.File]::WriteAllText((Join-Path $outputDirectory "$functionName.ts"), "$helpers`n$entrySource", [System.Text.UTF8Encoding]::new($false))
}
Write-Output "Prepared dashboard entrypoints in $outputDirectory"
