# Security Policy

## Supported versions

Only the latest release on Google Play receives security fixes.

## Reporting a vulnerability

Please **do not open a public issue** for security problems. Report them
privately through
[GitHub private vulnerability reporting](https://github.com/wilanwell/PengajianAM/security/advisories/new)
or the support email listed on the app's Google Play page.

Include the steps to reproduce, the affected version and the impact. I aim to
reply within 7 days and to fix confirmed issues before any public disclosure.

## How this project handles security

- **No secrets in the repository.** Only the Supabase *publishable* key ships
  with the app (`config/supabase.json`). It is public by design, and every
  table is protected by Row Level Security. Service-role keys, signing keys and
  API keys are kept outside git and supplied at run time.
- **Least privilege in the database.** RLS on every table, no `anon` execute
  rights on functions, and a pinned `search_path` on `SECURITY DEFINER`
  functions.
- **Server-authoritative logic.** Quiz scoring, timing and ranked XP are
  computed in Postgres, not trusted from the client.
- **Privacy.** Uploaded photos are stripped of EXIF/GPS metadata, and
  leaderboard entries use pseudonyms.
- **Automated checks.** CI runs static analysis and tests on every push, and
  Dependabot keeps dependencies and GitHub Actions up to date.

The most recent review is documented in
[docs/security-review-2026-11-12.md](docs/security-review-2026-11-12.md).
