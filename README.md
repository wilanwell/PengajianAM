# Pengajian AM STPM Objektif

Aplikasi Android untuk latihan soalan objektif Pengajian Am STPM (Semester 1–3).

- **Kuiz mengikut topik** dalam mod latihan dan mod peperiksaan, dengan markah
  dan masa peperiksaan disahkan oleh pelayan.
- **Buku Kesilapan** dan **Latihan Peribadi** untuk mengulang kaji jawapan yang salah.
- **Latihan Bahagian C** untuk membina rangka esei.
- **Analitik topik**, sejarah kuiz dan **leaderboard** pilihan (dengan persetujuan).
- **Mod tetamu** yang boleh dipindahkan ke akaun selepas pendaftaran.

Dibina dengan Flutter, Riverpod, GoRouter dan Supabase (Auth, Postgres dengan RLS,
Storage dan Edge Functions).

## Struktur projek

| Laluan | Kandungan |
|---|---|
| `lib/app` | Permulaan aplikasi, router, sesi dan tema |
| `lib/core` | Konfigurasi, rangkaian, pelaporan ralat dan widget kongsi |
| `lib/features/<ciri>` | Setiap ciri dibahagi kepada `data`, `domain` dan `presentation` |
| `assets/` | Katalog soalan mod tetamu dan metadata Latihan Peribadi |
| `supabase/migrations` | Skema pangkalan data; sumber kebenaran untuk produksi |
| `supabase/functions` | Edge Functions (padam akaun, foto profil, penerangan AI) |
| `test/` | Ujian unit dan widget |

## Pemeriksaan kualiti

```powershell
flutter analyze
flutter test
```

Kedua-duanya dijalankan secara automatik oleh GitHub Actions
(`.github/workflows/ci.yml`) bagi setiap push dan pull request.

## Run and build

Standard launches and builds load the bundled public client configuration:

```powershell
flutter run
flutter build apk --release
```

In Android Studio, select the shared **Pengajian AM** run configuration. The
existing `main.dart` run configuration is also configured locally. In VS Code,
select **Pengajian AM** from Run and Debug.

Use an Android emulator for local debug runs while keeping the Play-installed
app on the phone. Debug and Play signing certificates differ; use a deliberately
separate development application ID before running both variants side by side.

`config/supabase.json` contains the project URL and public publishable key for
the client app and is declared in `pubspec.yaml` as an application asset. Do not
put a secret key or service-role key in this file. Optional `--dart-define`
values override it when both a URL and publishable key are supplied. A partial
override must match the bundled project. Startup failures display a retry
screen and log the underlying error instead of leaving the launch screen blank.

## Google Play releases

Production builds require the upload key configured in `android/key.properties`;
debug signing is never used as a release fallback. Follow
[the release checklist](docs/google-play-release.md) for signing backups,
backend deployment, automated and device tests, consent, Data Safety and public
legal-page hosting before publishing.

## Latihan Peribadi dan penilaian AI

The **Latihan Peribadi** feature opens
from Buku Kesilapan or Semester 2 quiz results. It analyses ABK skill tags, assembles five existing
practice questions (5, 10 or 15) and retains per-owner local drafts/results. It is not a
generative AI integration; the shipped feature works without an AI account or API request.
See [guest learning](docs/guest-mode.md#personal-practice-prototype) for storage,
transfer, reset and future AI boundaries. Rebuild editorial tags with
`python tools/build_personal_practice_metadata.py`.

The separate internal [Groq explanation evaluator](tools/ai_evaluation/README.txt)
now includes 20 new synthetic prospective scenarios and 20 freshly generated
regression cases. With the v8 prompt, reference renderer and spelling rules
frozen before inference, Groq Free/120B returns all 40 responses. Assistant
review accepts 19/20 final explanations in each suite. One reference contrast
incorrectly describes counts as rates; an old signed-line case regresses when
AI supplies an irrelevant self-check. The no-regression gate fails: HOLD for
app integration. All 59 technical tests pass, separately from content quality.

The earlier 20/20 reference+AI development result remains preserved in
`build/release-checks/groq-abk-20-v8/report.html`. It was not raw-model accuracy
or independent validation. The prospective report is
`build/release-checks/groq-abk-prospective-v1/report.html`, with all 40 raw/final
responses, preregistered criteria, prior self-checks and per-case findings.
The same assistant authored/reviewed the new cases; teacher approval and broader
repeated/new-case validation remain pending. This developer tool is not
connected to the Android app and does not publish generated content.

The first Gemini 3.8 Flash request returned HTTP 429 and stopped without retry;
its frozen source/result remain under `build/release-checks/gemini-abk-comparison-v1/`.
The user then explicitly approved a separate Free Gemini 3.5 Flash-Lite batch.
All twenty original cases received HTTP 200. Assistant review accepts 18/20 raw
and 19/20 final reference+AI explanations, versus 7/20 and 19/20 for the matching
Groq cases. Case 20 was rejected for a self-check containing a question plus an
instruction; the no-regression gate fails. All 80 technical tests pass. The
report is `build/release-checks/gemini-abk-flash-lite-v1/report.html`.

Only the original development cases were compared; Gemini has not yet been
evaluated on the twenty new scenarios, and the known count/rate reference
template error remains unfixed. Billing and app integration remain disabled.
The first exposed key was revoked before use; only its approved replacement
was used, and temporary credential files were removed after each process.
