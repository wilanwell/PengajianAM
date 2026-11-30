# Pengajian AM STPM Objektif

An Android revision app for Malaysian STPM Pengajian Am, covering Semesters 1–3. Its workflow connects topic practice, mistake review and targeted exercises.

The engineering work focuses on trustworthy quiz results, recovery after interruptions, account ownership and careful evaluation of learning content.

## Features

- Topic quizzes in practice and exam modes, with server-validated scores and exam timing.
- A Mistake Book (**Buku Kesilapan**) and Personal Practice (**Latihan Peribadi**) for reviewing incorrect answers.
- Section C practice for developing essay outlines.
- Topic analytics, quiz history and an optional leaderboard with user consent.
- Guest learning that can be transferred to an account after registration.

## Learning approach

ABK practice asks students to distinguish data structures, units and suitable visual media. Personal Practice uses recorded mistakes to suggest focused revision with existing questions. Section C practice helps students identify essay requirements and organize an outline.

The content review checks ambiguity, syllabus fit and guessing cues. These features are intended to support reasoning; measured improvements in learning outcomes have not been established.

## Design decisions

| Concern | Design response | Trade-off |
| --- | --- | --- |
| Trustworthy results | Submit selected answers for server validation; keep client timing outside the submission payload | Server-backed results require a valid session and a successful request |
| Interrupted quizzes | Serialize owner-scoped draft saves and validate restored sessions | Device-local recovery depends on readable storage and session compatibility |
| Guest-to-account transfer | Recalculate imported results and retain durable receipts for retries | Guest work earns personal progress, with zero competitive XP |
| Question quality | Review units, competing interpretations and statement-combination patterns | Balanced answer letters and large banks alone do not establish quality |
| AI assistance | Retain reference review and restrict the pilot to evidence selection | Internal evaluation scores do not establish accuracy on arbitrary new questions |

Read the [engineering decisions](docs/engineering-decisions.md) for the failure cases, rationale and links to source, tests and dated reviews.

## Technology

The app uses Flutter, Riverpod, GoRouter and Supabase: Authentication, PostgreSQL with Row Level Security, Storage and Edge Functions.

<a id="struktur-projek"></a>

## Project structure

| Path | Purpose |
| --- | --- |
| `lib/app` | App startup, routing, sessions and theme |
| `lib/core` | Configuration, networking, error reporting and shared widgets |
| `lib/features/<feature>` | Feature modules split into `data`, `domain` and `presentation` |
| `assets/` | Guest question catalog and Personal Practice metadata |
| `supabase/migrations` | Versioned database schema and production migration source |
| `supabase/functions` | Edge Functions for account deletion, profile photos and the AI evidence pilot |
| `test/` | Unit and widget tests |

## Run and build

From the repository root:

```powershell
flutter pub get
flutter run
flutter build apk --release
```

In Android Studio, select the shared **Pengajian AM** run configuration. In VS Code, select **Pengajian AM** from Run and Debug.

Standard launches load the bundled public client configuration from `config/supabase.json`, which is declared as an application asset in `pubspec.yaml`. It contains the project URL and public publishable key. Never put a secret key or service-role key in this file.

Optional `--dart-define` values override the bundled configuration when both a URL and publishable key are supplied. A partial override must match the bundled project. Startup failures show a retry screen and log the underlying error.

Use an Android emulator for debug runs while keeping the Play-installed app on the phone. Debug and Play signing certificates differ. Running both variants side by side requires a separate development application ID.

<a id="pemeriksaan-kualiti"></a>

## Quality checks

```powershell
flutter analyze
flutter test
```

[GitHub Actions](.github/workflows/ci.yml) runs formatting, analysis and Flutter tests for pushes to `main` and pull requests. It also type-checks and tests the Edge Functions.

<a id="latihan-peribadi-dan-penilaian-ai"></a>

## Personal Practice and AI evaluation

Personal Practice opens from the Mistake Book or Semester 2 quiz results. It uses ABK skill tags to assemble short sessions from existing questions and stores drafts and results separately for each owner. The base practice flow does not require a generative AI request. See [guest learning and Personal Practice](docs/guest-mode.md#personal-practice-prototype) for storage, transfer and reset behavior.

Rebuild the editorial metadata with:

```powershell
python tools/build_personal_practice_metadata.py
```

The repository also contains a restricted [AI evidence-selection pilot](supabase/functions/practice-ai/README.txt). It selects verbatim fragments from eligible questions; it does not generate questions or factual explanations. Ordinary builds omit pilot controls unless `PRACTICE_AI_PILOT_USER_IDS` is supplied, and the server independently authorizes requests. The pilot notes record dated deployment and device observations, rather than establishing its current live availability.

Separate [developer evaluation notes](tools/ai_evaluation/README.txt) document Groq and Gemini experiments, reference rendering, rejected outputs and regression gates. Those historical scores come from internal assistant review and do not establish independent accuracy or teacher approval. Local reports under `build/release-checks/` are ignored build artifacts and may be unavailable in a fresh clone.

## Google Play releases

Production builds require the upload key configured in `android/key.properties`; debug signing is not a release fallback. Follow the [release checklist](docs/google-play-release.md) for signing backups, backend deployment, automated and device tests, consent, Data Safety and public legal pages.

Release notes record the status observed at the time. Check Play Console for the current review and rollout status before publishing.

## Security

See the [security policy](SECURITY.md) for how to report a vulnerability and how secrets, database access and personal data are handled.
