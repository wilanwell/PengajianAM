# Authentication domain migration

Target: `https://pengajianam-stpm.pages.dev/email-confirmed`.

## Prepared locally

- Native signup/resend use the Cloudflare constant; incoming legacy links remain accepted.
- Android declares the new HTTPS host in a separate verified intent filter.
- Official site build serves confirmation HTML/JS directly, with matching inline script CSP hash and existing Play signing certificate association.
- Legacy site is unchanged. Existing installed releases still explicitly request the legacy signup redirect until updated.

## Deployment order and remaining verification

1. Sign in to Cloudflare; upload the verified official-site ZIP to the existing project.
2. Run the live verification script and inspect the browser callback with synthetic credentials; verify credentials are removed before subresources and the app button uses the owned fallback.
3. In the correct Supabase project `lsgthdkglziuzitkmcyn`, preserve the complete current allowlist, add the exact Cloudflare callback and set it as Site URL. Retain password recovery and web callbacks. These hosted changes have not yet been made.
4. Build/release the Android update with the new host, test Play-signed Android domain verification and a real fresh email, resend, expired link, guest upgrade/progress transfer and no-session login fallback.
5. Keep the legacy host reachable for existing emails and older app versions. Deleting it is a separate retirement decision after adoption is confirmed.

## Live website deployment — 25 November 2026

Cloudflare Pages Direct Upload completed successfully in the existing
`pengajianam-stpm` project, Production environment. `verify_live.ps1` passed
all 19 checks, including the direct callback, stylesheet, script, Play signing
association, legal pages and legacy callback availability.

A browser visit with a synthetic PKCE code confirmed that the new page removes
the code from the address bar, renders the completion state and supplies the
custom-scheme app button. This is a synthetic UI check, not real authentication.

After owner sign-in, the dashboard confirmed the correct project and Wilan
account. Added the exact Cloudflare callback to the six existing redirect URLs
(seven total), preserving recovery, localhost, Vercel web and legacy routes.
Set hosted Site URL to the Cloudflare callback; Supabase confirmed both saves.

A live `/auth/v1/verify` request with an invalid synthetic token and the new
redirect returned HTTP 303 to `pengajianam-stpm.pages.dev/email-confirmed`
with `otp_expired`, proving the hosted error redirect uses the new destination.
No real email or successful token exchange is claimed by that check.

Signed AAB 1.6.1 (21) was built, validated and published to Internal testing;
Play confirms Available to internal testers. Full Flutter suite: 750 passed;
analysis clean. Real-email testing on a Play-installed phone remains pending.
Existing installed apps still explicitly supply the legacy redirect until the
new Android release is distributed. The legacy site remains necessary meanwhile.
