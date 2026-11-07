param(
    [string]$Keytool = 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'
)
$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$propertiesPath = Join-Path $projectRoot 'android\key.properties'
$signingDirectory = Join-Path ([Environment]::GetFolderPath('UserProfile')) '.android\pengajianam-signing'
$storePath = Join-Path $signingDirectory 'upload-keystore.jks'
if ((Test-Path -LiteralPath $propertiesPath) -or (Test-Path -LiteralPath $storePath)) {
    throw 'Signing material already exists. Preserve the existing key; do not generate a replacement.'
}
if (-not (Test-Path -LiteralPath $Keytool)) { throw 'Pass -Keytool with the JDK keytool.exe path.' }
New-Item -ItemType Directory -Path $signingDirectory -Force | Out-Null
$identity = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$acl = Get-Acl -LiteralPath $signingDirectory
$acl.SetAccessRuleProtection($true, $false)
$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
    $identity, 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow'))
Set-Acl -LiteralPath $signingDirectory -AclObject $acl
$password = [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(36))
try {
    $env:PENGAJIANAM_KEY_PASSWORD = $password
    & $Keytool -genkeypair -noprompt -keystore $storePath -storetype JKS `
        -alias upload -keyalg RSA -keysize 3072 -validity 10000 `
        -dname 'CN=Pengajian AM STPM Upload, O=Welljoel, C=MY' `
        -storepass:env PENGAJIANAM_KEY_PASSWORD -keypass:env PENGAJIANAM_KEY_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw 'keytool failed; signing was not configured.' }
    $portablePath = $storePath.Replace('\', '/')
    [IO.File]::WriteAllText($propertiesPath,
        "storeFile=$portablePath`nstorePassword=$password`nkeyAlias=upload`nkeyPassword=$password`n")
    $fileAcl = Get-Acl -LiteralPath $propertiesPath
    $fileAcl.SetAccessRuleProtection($true, $false)
    $fileAcl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($identity, 'FullControl', 'Allow'))
    Set-Acl -LiteralPath $propertiesPath -AclObject $fileAcl
    Write-Output "Upload key created at $storePath. Back up this key and android/key.properties securely."
} finally {
    Remove-Item Env:PENGAJIANAM_KEY_PASSWORD -ErrorAction SilentlyContinue
}
