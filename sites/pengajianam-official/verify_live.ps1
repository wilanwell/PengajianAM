$ErrorActionPreference = 'Stop'
$baseUrl = 'https://pengajianam-stpm.pages.dev'
$oldUrl = 'https://pengajianam-stpm-legal.navy-rhea-0804.chatgpt.site'
$handler = [System.Net.Http.HttpClientHandler]::new()
$handler.AllowAutoRedirect = $false
$client = [System.Net.Http.HttpClient]::new($handler)
$client.Timeout = [TimeSpan]::FromSeconds(45)
$results = [System.Collections.Generic.List[object]]::new()
try {
    foreach ($path in @('/', '/privacy-policy', '/terms-of-use', '/delete-account', '/styles.css', '/assets/logo.png', '/assets/01-utama.png', '/assets/03-kuiz.png', '/assets/05-buku-kesilapan.png', '/assets/06-analitik.png', '/robots.txt', '/page-that-does-not-exist')) {
        $response = $client.GetAsync($baseUrl + $path).GetAwaiter().GetResult()
        $expected = if ($path -eq '/page-that-does-not-exist') { 404 } else { 200 }
        if ([int]$response.StatusCode -ne $expected) { throw "Unexpected HTTP status for $path : $($response.StatusCode)" }
        if ($path -in @('/', '/privacy-policy', '/terms-of-use', '/delete-account')) {
            $body = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
            if ($body -notmatch 'Pengajian AM STPM') { throw "Wrong HTML at $path" }
            if (-not $response.Headers.Contains('Content-Security-Policy')) { throw 'Missing CSP' }
            if (($response.Headers.GetValues('Referrer-Policy') -join '') -ne 'no-referrer') { throw 'Missing referrer protection' }
        }
        $results.Add(@{url=$baseUrl+$path; status=[int]$response.StatusCode})
        $response.Dispose()
    }
    $response = $client.GetAsync($baseUrl+'/email-confirmed?code=synthetic-route-check&verification=1').GetAwaiter().GetResult()
    if ([int]$response.StatusCode -ne 200) { throw 'New callback must return HTML directly' }
    $body = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if ($body -match 'chatgpt.site' -or $body -notmatch 'id="open-app"') { throw 'Incorrect new callback HTML' }
    $results.Add(@{check='Cloudflare callback served directly with owned app fallback'; status='passed'})
    $response.Dispose()
    foreach ($path in @('/email-confirmed.js', '/confirmation.css', '/.well-known/assetlinks.json')) {
        $response = $client.GetAsync($baseUrl+$path).GetAwaiter().GetResult()
        if ([int]$response.StatusCode -ne 200) { throw "New auth resource failed: $path" }
        $local = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot ('dist'+$path)))
        $remote = $response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
        if ([Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($remote)) -ne [Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($local))) { throw "New auth resource differs: $path" }
        $results.Add(@{url=$baseUrl+$path; status=200})
        $response.Dispose()
    }
    foreach ($path in @('/email-confirmed', '/email-confirmed.js', '/.well-known/assetlinks.json')) {
        $response = $client.GetAsync($oldUrl+$path).GetAwaiter().GetResult()
        if ([int]$response.StatusCode -ne 200) { throw "Old auth resource failed: $path" }
        if ($path -eq '/.well-known/assetlinks.json') {
            $data=$response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
            $expected=[System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot '../pengajianam-legal/dist/.well-known/assetlinks.json'))
            $hash=[Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($data))
            $expectedHash=[Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($expected))
            if ($hash -ne $expectedHash) { throw 'Old live App Links differ from verified local certificates' }
        }
        $results.Add(@{url=$oldUrl+$path; status=[int]$response.StatusCode})
        $response.Dispose()
    }
    @{base=$baseUrl; checks=$results; status='passed'} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'live-verification.json') -Encoding utf8
    [pscustomobject]@{Status='passed'; Checks=$results.Count; URL=$baseUrl}
} finally { $client.Dispose(); $handler.Dispose() }
