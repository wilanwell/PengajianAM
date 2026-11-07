# Email confirmation redirect

Updated: 20 October 2026.

## Production configuration

Project: `lsgthdkglziuzitkmcyn`.

The hosted Supabase Auth Site URL previously used `http://localhost:3000`.
Signup in the installed release did not supply `emailRedirectTo`, so users
reached an unavailable localhost page after clicking their verification email.

The hosted Site URL is now:

`https://pengajianam-stpm-legal.navy-rhea-0804.chatgpt.site/email-confirmed`

Allowed redirect URLs:

- `https://pengajianam-stpm-legal.navy-rhea-0804.chatgpt.site/email-confirmed`
- `com.welljoel.pengajianam://reset-password/`

The default signup email template uses `{{ .ConfirmationURL }}`. Supabase
verifies the email before redirecting to the owned HTTPS destination. From
Android release 1.0.1 (2), this is a verified Android App Link. The app opens
Utama after obtaining a confirmed session, or Log Masuk when no session can be
obtained. Opening a link on another device without its PKCE verifier safely
falls back to Log Masuk; email verification still occurs at Supabase.

If Android/browser settings keep the link in the browser, the public page
offers a Buka aplikasi button with a package-specific Android intent and a
web fallback. Older app versions can continue signing in manually. The page
handles PKCE codes, implicit token callbacks, expired/used links and direct
visits. It does not exchange a code or store session tokens. It removes query/fragment
credentials before loading subresources, sets no-referrer, and permits no
outbound connections through its CSP. A direct visit does not claim success.

`SupabaseAuthSessionRepository.signUp` now explicitly supplies this HTTPS URL
for future app releases. The hosted Site URL also fixes the existing installed
release without an AAB update. Password recovery keeps its dedicated app link.
Local `supabase/config.toml` remains a local-development configuration; editing
that file alone does not update hosted Auth URL settings.

## Public page deployment

Sites project: `appgprj_6ad2d36dfa308191a06bdb6201d846e9`.
Public audience retained. Version 4 deployed successfully.

Source commit: `23fc74ddeffa016027cf51014f0cfb081e532542`.

Page: `sites/pengajianam-legal/dist/email-confirmed.html`.
Existing legal pages and official branding retained.

## Verification

- Full Flutter suite: 474 passed, including 21 authentication tests covering
  signup HTTP requests, confirmed/missing/revoked sessions, PKCE exchange,
  cross-device missing verifiers, cold/warm links, duplicate callbacks,
  untrusted links and recovery routing.
- Flutter analysis of lib and authentication tests: no issues.
- Landing page tests: 9 passed, including credential cleanup, Android intent
  fallback, error precedence and direct visits.
- Public `.well-known/assetlinks.json` returns HTTP 200 with JSON content type;
  Google Digital Asset Links check returned `linked: true` for the package and
  Play App Signing certificate. The upload certificate is intentionally different.
- Signed AAB 1.0.1 (2) passes jarsigner and bundletool validation, with HTTPS
  autoVerify and custom callback filters in the packaged manifest.
- New Play-signed version still needs a real-phone confirmation-link check
  after the Closed testing update becomes available. Automated tests do not
  prove browser/OS routing on every phone.
- Local browser visual check and live browser error-page check passed.
- Public page returns HTTP 200.
- Hosted verification endpoint returns HTTP 303 to the new HTTPS page for
  both legacy localhost and explicit HTTPS signup redirect requests. Invalid
  test tokens correctly yield `otp_expired` rather than success.
- Hosted recovery verification still redirects to the app recovery URI.
- User reopened the actual previously problematic confirmation link and
  confirmed that the page opened and login succeeded on the installed app.

Before custom SMTP was configured, a separate new-account email test returned
`over_email_send_rate_limit` from Supabase. No repeated send attempts were made.
That initial redirect fix was verified with the user's existing real link.
The subsequent SMTP setup and new-account verification are recorded below.

Evidence (generated, ignored): `build/release-checks/` contains
`email-confirmation-redirect-tests.json`, `auth-confirmation-url-config.png`,
and `email-confirmation-expired-live.png`.

## Custom SMTP for closed testing

Configured and verified on 20 October 2026 (Asia/Kuala_Lumpur).

- Provider: Brevo, Free plan, 300 emails per day at setup time.
- Host: `smtp-relay.brevo.com`, port `587`.
- Sender name: `Pengajian AM STPM Objektif`.
- Sender email: `joelwelljoelwaltervia@gmail.com`.
- Sender authentication: Brevo account email and phone verified by the owner.
- Brevo replaces the free Gmail sender domain with its sending domain; actual
  test messages displayed `joelwelljoelwaltervia@12526426.brevosend.com`.
- Active SMTP key name: `Supabase PengajianAM Auth v2`, Standard variant, expiry
  20 October 2027. Brevo also expires keys after 90 days without use.
- The owner explicitly authorized transferring the existing SMTP key from the
  browser clipboard to the project's Supabase SMTP Password field and saving.
  Keys are not written to application/source files. During certificate setup,
  the old clipboard key was accidentally exposed in a tool result. The owner
  generated v2 and explicitly authorized its transfer and old-key deactivation.
  The replacement was transferred without printing its value. The old key
  `Supabase PengajianAM Auth` now shows Deactivated; v2 shows Active.
- Supabase custom SMTP was saved, reloaded and confirmed enabled with the
  Brevo host and port. SMTP credentials are held in Supabase configuration.
- Email rate limit: **60 emails/hour**, saved and confirmed after reload.
- Per-recipient minimum email interval: **60 seconds**, retained.
- Other Auth request limits and mandatory email confirmation retained.

The hourly and daily limits are separate. Confirmation, resend and recovery
emails share sending capacity. The Free plan does not provide unlimited mail.

### Live verification through Brevo

The normal installed-release signup flow (PKCE, default Site URL) was tested
using the dedicated owner-controlled alias
`joelwelljoelwaltervia+confirmtest20261020@gmail.com`:

1. Signup returned a user and required confirmation, without an email-rate
   limit error.
2. Login before confirmation failed with `email_not_confirmed`, as expected.
3. Brevo recorded the signup message as **Delivered** at 21:11.
4. The owner received the message and opened its confirmation link successfully.
5. Password login then succeeded with `emailConfirmed: true`.
6. A password recovery request was accepted and its message was recorded as
   **Delivered** at 21:14. The test did not change the account password.
7. After rotation to v2, a recovery email was delivered at 21:34. A further
   normal SDK recovery request was accepted after the old key was deactivated.

No new APK/AAB is required for this server configuration change.

Generated evidence in `build/release-checks/`:

- `supabase-brevo-smtp-enabled.png`
- `supabase-email-limit-60.png`
- `brevo-confirmation-delivered.png`
- `brevo-auth-emails-delivered.png`
- `smtp-v2-active-old-inactive.png` (actual old-key status: Deactivated)
- `android-app-links-verification.json`
- `email-confirmation-app-link-live.png`

## Callback ownership and recovery

`AuthCallbackNavigationListener` handles initial links and link-stream events.
`AuthCallbackService` alone exchanges the callback through the Supabase SDK;
SDK automatic URI detection and Flutter's router deep-link processing are
disabled to prevent double exchanges and credential-bearing router URLs.
Only exact owned HTTPS/custom callback destinations are accepted. Callback
errors become fixed messages; raw tokens and URL parameters are not logged
or passed to GoRouter. Existing-session fallback validates the user with Auth.
The normal authenticated-session preparation clears stale account data before
opening Utama. Recovery callbacks retain the separate reset-password screen.

Provider references:

- https://supabase.com/docs/guides/auth/auth-smtp
- https://supabase.com/docs/guides/auth/rate-limits
- https://help.brevo.com/hc/en-us/articles/208589409-About-Brevo-s-pricing-plans
- https://help.brevo.com/hc/en-us/articles/7959631848850-Create-and-manage-your-SMTP-keys

## Operational checks

When moving to a custom domain, publish and test the replacement page before
changing the hosted Site URL, allowlist and application constant. Keep the
password-reset URI. Use exact owned HTTPS URLs instead of a wildcard.

To revert only the page implementation, deploy the preceding saved Sites
version; retain a reachable confirmation destination in Auth settings. Do not
restore localhost as the production Site URL.

## Play-installed phone verification — 20 October 2026

On the connected Xiaomi 23090RA98G, Android package inspection initially
showed version 1.0.0 (1). The owner then completed the Google Play Update.
Fresh inspection confirms versionName 1.0.1, versionCode 2, installer
com.android.vending and the expected Play signing certificate. Android reports
the confirmation HTTPS domain as verified. This proves install and domain
association; the real-email callback test is still in progress.

Phone automated taps remain denied by INJECT_EVENTS, so the owner performs
the guided touches. Automatic approval review also rejected an adb URL-launch
command for the public confirmation URL as blocked by policy, without a
specific reason. The blocked command was not retried using an alternate route.
The owner will click the actual email link directly on the phone.

Evidence: build/release-checks/phone-auth-app-links-verification.json.

### Real confirmation email on phone

The owner registered the dedicated +applink20261020 test alias in the
Play-installed app, received the confirmation email, clicked its link and
reported that it opened the app and signed in automatically. A fresh guarded
phone capture independently confirms the learning app foreground with main
navigation available, currently on Ranking after owner navigation. The exact
landing screen at callback time and cold-versus-warm launch were not captured.
No password or email token was collected. Evidence:
build/release-checks/phone-email-confirmation-authenticated.png.

The owner was then guided to log out and use the public confirmation page
Buka aplikasi button to test no-session fallback to Log Masuk. Its outcome
is pending; it is not counted as passed yet.

### No-session fallback result

The owner logged out, opened the public confirmation page in Chrome on the
phone, pressed Buka aplikasi, and reported that Log Masuk appeared. This
completes the guided positive-session and no-session flow checks on the
Play-installed 1.0.1 (2). The no-session screen was not independently captured:
the phone was in another app when checked, so no unrelated screenshot was
taken. Cold/warm callback launch classification remains unrecorded; the
automated listener tests cover both, without claiming both were separately
observed on this phone. No app/backend changes were needed after these checks.
