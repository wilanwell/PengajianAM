<p align="center">
  <img src="docs/assets/app-logo.png" alt="Pengajian AM STPM Objektif logo" width="120">
</p>

<h1 align="center">Pengajian AM STPM Objektif</h1>

<p align="center">
  An Android app that helps Malaysian STPM students practise objective questions
  for Pengajian Am (General Studies), Semesters 1–3.<br>
  <em>Aplikasi Android untuk latihan soalan objektif Pengajian Am STPM.</em>
</p>

<p align="center">
  <a href="https://play.google.com/store/apps/details?id=com.welljoel.pengajian_am_stpm_objektif"><img alt="Get it on Google Play" src="https://img.shields.io/badge/Google_Play-Live-34A853?logo=googleplay&logoColor=white"></a>
  <a href="https://github.com/wilanwell/PengajianAM/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/wilanwell/PengajianAM/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white">
  <img alt="Supabase" src="https://img.shields.io/badge/Supabase-3FCF8E?logo=supabase&logoColor=white">
</p>

## Screenshots

| Home | Topics | Quiz |
|---|---|---|
| <img src="release/google-play/graphics/screenshots/01-utama.png" width="220"> | <img src="release/google-play/graphics/screenshots/02-topik.png" width="220"> | <img src="release/google-play/graphics/screenshots/03-kuiz.png" width="220"> |
| **Results** | **Mistake Book** | **Analytics** |
| <img src="release/google-play/graphics/screenshots/04-keputusan.png" width="220"> | <img src="release/google-play/graphics/screenshots/05-buku-kesilapan.png" width="220"> | <img src="release/google-play/graphics/screenshots/06-analitik.png" width="220"> |

## Features

- **Topic quizzes** in practice and exam modes. Scores and exam time are
  computed on the server, so they cannot be changed from the client.
- **Mistake Book** and **Personal Practice** let learners revisit wrong answers.
- **Section C practice** for building essay outlines.
- **Topic analytics**, quiz history and an opt-in, privacy-preserving
  **leaderboard**.
- **Guest mode** that works offline. Progress moves into an account after sign-up.
- Account deletion, privacy policy and Play Data Safety disclosures.

## Tech stack

| Layer | Technology |
|---|---|
| App | Flutter, Dart, Riverpod, GoRouter |
| Backend | Supabase: Auth (PKCE), Postgres with Row Level Security, Storage |
| Server logic | Postgres functions and Deno Edge Functions (TypeScript) |
| Quality | `flutter analyze`, `dart format`, unit and widget tests in GitHub Actions |
| Release | Google Play (closed testing → production), signed release builds |

## Architecture

```mermaid
flowchart LR
  App["Flutter app<br/>Riverpod · GoRouter"] -->|"PKCE auth, RPC"| DB[("Postgres + RLS")]
  App -->|"photo upload, account deletion"| EF["Edge Functions<br/>(Deno)"]
  EF --> DB
  EF --> ST[("Storage<br/>private bucket")]
  App -. "guest mode, offline" .-> Local[("Local storage")]
```

Each feature in `lib/features/<feature>` is split into `data`, `domain` and
`presentation` layers. The database schema lives in versioned migrations and is
the source of truth for production.

## Engineering highlights

- **Server-authoritative scoring.** A quiz starts without the answer key, and
  scoring and elapsed time are computed in Postgres. Database triggers limit
  ranked XP to stop leaderboard farming by scripts.
- **Security review.** Includes RLS on every table, pinned `search_path` on
  `SECURITY DEFINER` functions and EXIF/GPS stripping for profile photos. See
  [docs/security-review-2026-11-12.md](docs/security-review-2026-11-12.md).
- **Privacy by design.** Leaderboard entries use per-period pseudonyms
  (`Pelajar-XXXX`), never a real name or user id.
- **Guest-to-account migration.** Offline progress is imported once and
  validated on the server, and it never awards ranked XP.
- **Test suite.** 130+ test files and 50+ versioned database migrations, with CI on every
  push and pull request.

## Project structure

| Path | Contents |
|---|---|
| `lib/app` | App start-up, router, session and theme |
| `lib/core` | Configuration, networking, error reporting and shared widgets |
| `lib/features/<feature>` | Feature modules (`data` / `domain` / `presentation`) |
| `supabase/migrations` | Database schema, RLS policies and functions |
| `supabase/functions` | Edge Functions (account deletion, profile photos, AI explanations) |
| `test/` | Unit and widget tests |
| `docs/` | Release process, design notes and legal pages |

## Getting started

Requirements: Flutter (stable) and an Android emulator or device.

```bash
flutter pub get
flutter run
```

Quality checks (also run by CI):

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

`config/supabase.json` holds only the project URL and the **public**
publishable key. Never put a secret or service-role key there. Optional
`--dart-define` values override it.

Release builds require an upload key in `android/key.properties`. Debug signing
is never used as a fallback. See [the release checklist](docs/google-play-release.md).

## Further reading

- [Guest mode and Personal Practice](docs/guest-mode.md)
- [AI explanation evaluation (developer tool, not shipped)](docs/ai-evaluation.md)
- [Google Play release process](docs/google-play-release.md)
- [Security policy](SECURITY.md)

## Author

Built by **Welljoel Ali @ Walter** ([@wilanwell](https://github.com/wilanwell)).
AI coding tools assisted development. I own the product design, technical
decisions, testing and releases.

## License

© 2026 Welljoel Ali @ Walter. All rights reserved. The source is published for
portfolio purposes only and may not be reused or redistributed without permission.
