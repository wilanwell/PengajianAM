# Security and privacy review — 12 November 2026

Scope: Supabase project (database grants, RLS, SECURITY DEFINER RPCs, storage,
Auth, Edge Functions), the public API as an anonymous attacker, the Android
app (configuration, secrets, local data, deep links) and personal-data
handling. Production 1.4.7 (14); 85 accounts, mostly `gmail.com` and
`moe-dl.edu.my` (school pupils). Testing was non-destructive: read-only
queries and requests that must be refused.

## Findings

| # | Severity | Finding | Status |
|---|---|---|---|
| 1 | **High** (integrity) | Ranked XP could be farmed without limit: no pacing, daily or volume limit on quizzes, and answer keys are learnable (guest catalogue in the APK, quiz reviews). A script could own the leaderboard. | **Fixed in production** — `20261112085101_limit_ranked_xp_and_request_flooding.sql` |
| 2 | **Medium** (availability) | One account could flood the database: unlimited quiz sessions and up to 1,000 × 100-question guest imports per call, unlimited calls (free tier: 500 MB). | **Fixed in production** (same migration) |
| 3 | **Medium** (privacy) | Profile photos kept EXIF, including GPS coordinates (image_picker copies EXIF on Android); leaderboard viewers can download opted-in photos. 5 photos stored, 3 visible. | **Fixed in production** — `profile-photo-upload` v6; 5 photos stored before the fix keep their metadata |
| 4 | Low | Leaked-password protection is off and the minimum password length is 6. | Needs Supabase Pro / Auth settings |
| 5 | Low | `android:allowBackup` defaults to true: the Supabase refresh token in SharedPreferences is included in Google backups (encrypted with the user's screen lock). Excluding it would also drop guest progress backups. | Accepted risk, documented |
| 6 | Low | Legal pages and the HTTPS App Link use a subdomain on a third-party hosting platform. Losing it would break App Link verification; sign-in uses PKCE, so an intercepted link alone cannot sign in. | Recommend an owned domain |

### 1. Ranked XP cheating — fix

A trigger on `public.quiz_attempts` limits ranked XP (`earned_xp`, the only
source of weekly/monthly ranking): 0 when a standard quiz is finished faster
than **2 s per question** (server-measured `elapsed_seconds`), and at most
**4,000 per Malaysian day** (busiest real learner: 3,480). Attempts are always
kept. Lifetime private XP shown on the profile is not changed by the cap.

### 2. Flooding — fix

At most **60 quiz sessions per user per hour** (real peak: 2) and **2,000
imported guest attempts per account** (real peak: 2).

### 3. Photo metadata — fix

`supabase/functions/_shared/strip-image-metadata.ts` rewrites each upload
before storage: JPEG keeps only JFIF/ICC/Adobe segments and a rebuilt minimal
EXIF holding just Orientation; PNG and WebP keep only rendering chunks
(allowlists). Pixel data is byte-identical; malformed files are rejected (415).

## Verified as secure

- **Anonymous attacker:** every table, RPC and Edge Function refuses access
  (401); schema introspection needs a secret key; GraphQL is disabled;
  storage lists nothing. Only active essays are public, by design.
- **RLS:** every table returns only the caller's own rows; `private` schema has
  no grants to `anon`/`authenticated`; clients can update only six profile
  columns.
- **Functions:** no `anon` execute on any function; every SECURITY DEFINER
  function pins `search_path`; server-only functions (photo, cleanup, AI quota,
  v1 quiz) are not callable by users; moderator RPCs check the moderator role.
- **Leaderboard:** other learners appear as `Pelajar-XXXX` from a per-period
  id, never the user id or real name; blocks are honoured.
- **Photo access:** private bucket; copying another learner's `photo_path`
  is blocked by `validate_profile_photo_owner`.
- **Quiz answers:** start returns no answer key; scoring and elapsed time are
  computed on the server; guest imports never award ranked XP.
- **Account deletion:** verifies the caller's JWT, takes the email from it and
  re-checks the password on the server.
- **Uploads:** magic bytes must match the content type; 5 MB limit; server-made
  file names.
- **One email, one account:** unique indexes on `auth.users.email` and
  identities; 0 duplicates.
- **App:** no secret keys, keystores or `.env` files in git; only the
  publishable key ships; no cleartext traffic; only `MainActivity` exported.
- **Sign-up spike 10–11 Nov:** organic (confirmed accounts, Gmail and MOE
  pupil domains), not an attack.

## Applied on 12 November 2026

1. Migration `20261112085101_limit_ranked_xp_and_request_flooding.sql`
   applied. `supabase/verification/ranked_xp_limits.sql` (rolled back) passed
   all five checks: bot pace earns 0 ranked XP, learner pace keeps full XP,
   ranked XP stops at 4,000 per day, all triggers installed, the 61st session
   in an hour is refused. No test rows remained afterwards.
2. `profile-photo-upload` deployed as version 6 (single bundled file with the
   shared metadata stripper). Smoke test: OPTIONS 200, GET 405, missing or
   invalid token 401. A real signed-in upload has not been tested yet.

## Still open (owner)

1. The 5 photos stored before the fix may still carry metadata: ask their
   owners to re-upload, or replace the stored files.
2. Upload a phone photo with location turned on and confirm the stored copy
   has no GPS.
3. Auth settings: minimum password length 8; enable leaked-password
   protection when on Pro.
