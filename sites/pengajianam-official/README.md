# Official website — Cloudflare Pages

Published 3 November 2026 using Cloudflare Pages Direct Upload on the free account.

- Homepage: https://pengajianam-stpm.pages.dev/
- Privacy: https://pengajianam-stpm.pages.dev/privacy-policy
- Terms: https://pengajianam-stpm.pages.dev/terms-of-use
- Account deletion: https://pengajianam-stpm.pages.dev/delete-account

## Build and update

Run from the repository root:

```powershell
python sites/pengajianam-official/build_site.py
python sites/pengajianam-official/verify_site.py
```

Upload `cloudflare-pages.zip` as a new Production deployment inside the existing Cloudflare Pages project `pengajianam-stpm`. This archive contains only the public contents of `dist`, with `index.html` at its root. No account credentials, environment variables, app database records, or source repository are uploaded.

`build_site.py` imports the existing privacy/deletion wording and extracts all 13 terms sections from the native app. Styling is shared across all pages. App screenshots are demonstrations with sample data, labeled accordingly; they do not claim to depict the latest version. The homepage correctly describes Closed testing rather than general public availability. Update that status after the app actually launches.

## Callback migration prepared — 25 November 2026

Local source now serves `/email-confirmed` directly on Cloudflare, with the
reviewed credential-scrubbing/app handoff script, its own stylesheet, a matching
CSP script hash, and the existing Play signing association at
`/.well-known/assetlinks.json`. The old site has not been modified.

Deployment and hosted Supabase changes are **pending**, not verified live.
After deploying and passing `verify_live.ps1`, add the exact URL
`https://pengajianam-stpm.pages.dev/email-confirmed` to hosted Auth redirect URLs
and set it as Site URL. Preserve existing redirect URLs, including recovery and
web callbacks. Release the updated Android app (new host plus legacy incoming
host), then test fresh confirmation, resend, no-session fallback and guest
progress transfer on a Play-installed phone. Keep the old site/allowlist for
older app releases and emails already sent. Do not retire it during migration.

## Historical configuration before migration

Do **not** delete the old site or replace Supabase's Site URL merely because the legal website moved. Existing app releases declare that host in their Android App Links and signup redirect configuration:

`https://pengajianam-stpm-legal.navy-rhea-0804.chatgpt.site/email-confirmed`

This deployment leaves the old page, JavaScript, certificate association, Android manifest and Supabase Auth configuration unchanged. A request to `/email-confirmed` on the new site redirects with HTTP 307 to the fixed old callback; a synthetic query propagation check passed. URL fragments are inherited by browsers per standard redirect handling, but were not tested with a real email token in this deployment. There is no token processing or analytics on the new site.

Moving the verified callback itself later requires a separate app release, certificate association on the new host, allowlist/configuration updates, and real-device confirmation testing. Keep the old callback working for older releases and existing emails.

## Verification

- `python sites/pengajianam-official/verify_site.py`: legal text parity, headings, anchors, local assets, ZIP allowlist and unchanged callback hashes.
- `node --test sites/pengajianam-legal/tests/email-confirmed.test.cjs`: 9 existing callback tests passed.
- `./sites/pengajianam-official/verify_live.ps1`: 16 live HTTP checks passed, including all public pages/assets, security headers, actual 404, synthetic callback query redirect, old callback resources and live Android signing association.
- Browser: public homepage and legal pages viewed on desktop and at 320/390-pixel viewport sizes. No horizontal overflow observed. No real confirmation email was sent and no new phone authentication test was performed for this static-site deployment.
- Screenshots: `build/release-checks/cloudflare-official-2026-11-03/`.

No billing, paid domain, analytics, cookies, or third-party scripts were added to this static site.

## Play Console follow-up — 3 November 2026

At the owner's request, Store settings → Store Listing contact details → Website was changed to `https://pengajianam-stpm.pages.dev/` using Save and publish. Play Console confirmed **Change published** (store propagation can take an hour or longer).

App content → Privacy policy was changed to `https://pengajianam-stpm.pages.dev/privacy-policy`. Data safety → Delete account URL was changed to `https://pengajianam-stpm.pages.dev/delete-account`; other Data safety answers were left unchanged. The preview displayed both new legal URLs. Exactly two changes, Privacy policy and Data safety, were submitted in Publishing overview. Play Console confirmed **Changes in review**, with automated quick checks still running; approval and public propagation are pending Google.

Evidence: `build/release-checks/play-console-links-2026-11-03/`. The 16 live HTTP checks and local unchanged-auth checks passed again. The app release, Supabase Auth redirect settings, old confirmation site and Android App Links configuration were not modified.
