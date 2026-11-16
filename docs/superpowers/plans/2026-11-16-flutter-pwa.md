# Flutter PWA Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Add an installable Flutter PWA with offline guest learning, browser auth and a repeatable local preview.

**Architecture:** Keep the Flutter app and backend. A small browser bridge captures auth before routing, serializes guest storage across tabs and exposes PWA readiness/update state; a generated static allowlist drives a project-owned service worker.

**Tech Stack:** Flutter 3.44.4, Dart 3.12.2, Supabase Flutter v2, browser APIs, Node.js built-ins.

**Spec:** `docs/superpowers/specs/2026-11-16-flutter-pwa-design.md`

**Execution:** Implementation and independent review completed. Final evidence and external verification limits: `docs/pwa-verification-2026-11-16.md`. Checklist items retain their original wording; live email/device checks are explicitly limited in that report.

## Global Constraints

- Fasa pertama dibina dan disemak secara setempat.
- Tiada migrasi framework, naik taraf major Flutter/Supabase, penulisan semula kandungan peperiksaan, push notification atau billing.
- Fungsi akaun yang bergantung pada pelayan memerlukan Internet; offline pertama menyasarkan guest mode.
- Web tidak menjalankan semakan minimum build Android atau memaparkan tindakan Google Play.
- Preserve the initial dirty checkout. Work in place on `codex/flutter-pwa`; commit only files/hunks owned by this task, retaining the initial dirty work for the user.
- Execute inline under the user's explicit implementation approval; no additional process-choice approval is needed. Keep progress and verification evidence in `tmp/pwa-progress.md`.

## Review Focus

- Auth query/fragment survives initial Flutter routing; credentials are removed from URL and errors never log credentials.
- Cache excludes private data and missing assets cannot masquerade as a successful offline install.
- Two tabs never overwrite guest progress from stale preferences.
- A waiting worker never interrupts an active quiz; assets from the old build remain available until activation.
- Offline startup and browser storage failure provide truthful status, retaining Android update behavior.

### Task 1: Browser authentication and Android update isolation

**Files:** `lib/core/config/auth_callback_links.dart`, new `lib/core/platform/browser_bridge{,_stub,_web}.dart`, auth repository/service/listener, app update controller; matching existing auth/update tests and new callback link tests.

**Interfaces:** `AuthCallbackLinks.webCallback(Uri origin, {required bool recovery}) -> Uri`; `accepts` and `isRecovery` take optional `webOrigin`; bridge exports `initialAuthUri`, `clearAuthUri`, PWA state subscription and guest storage locking (native no-op). Repository accepts optional web origin, defaulting to browser origin on web.

- [x] Write failing tests for exact same-origin callback validation, confirmation/recovery redirects and ignored Android policy outside Android.
- [x] Run targeted Flutter tests and confirm the specified cases fail.
- [x] Implement links, callback ownership, platform policy guard and initial browser URI handling with conditional JS interop; preserve all Android links.
- [x] Run targeted auth/update/router tests. Expected: all pass.
- [x] Commit task-owned changes, leaving pre-existing changes unstaged.

### Task 2: Repeatable static PWA build and offline worker

**Files:** new `web/index.html`, `web/manifest.json`, icons, `web/pwa.js`, `web/pwa-worker.js`, `tools/build_pwa.mjs`, `tools/serve_pwa.mjs`, `tools/pwa/*.test.mjs`.

**Interfaces:** `node tools/build_pwa.mjs` builds the pinned Flutter project and writes a versioned static-resource manifest into the worker; `node tools/serve_pwa.mjs` serves `build/web` on `localhost:8787` with callback fallback, MIME types and appropriate no-cache headers. Browser bridge is `window.paBrowser`.

- [x] Add failing Node tests for worker installation failure, static-only fetches, navigation shell, readiness, safe activation and preview missing-asset behavior.
- [x] Run `node --test tools/pwa/*.test.mjs`. Expected: failures before implementation.
- [x] Implement generated asset hashes, complete-cache installation, same-origin allowlist, explicit waiting-worker activation and locally hosted CanvasKit/fonts; disable Flutter's legacy worker.
- [x] Build branding icons from the existing source using a deterministic image resize, not image generation.
- [x] Run Node tests and build web release. Expected: pass; every required asset exists and no private/server response is cached.
- [x] Commit task-owned files.

### Task 3: Flutter PWA status, guest storage and responsive shell

**Files:** new `lib/core/pwa/pwa_status.dart`, `lib/core/pwa/pwa_listener.dart`, bridge implementations, `lib/features/guest/data/guest_learning_store.dart`, `lib/app/app.dart`; new PWA widget tests and guest storage tests.

**Interfaces:** PWA state exposes offline readiness, install availability, waiting update and error. `withGuestStorageLock<T>(Future<T> Function() action)` serializes browser storage with Web Locks; reload preferences inside each cross-tab transaction. Native locking preserves current behavior.

- [x] Write failing tests for ready/error/update UI, explicit reload confirmation, preserving content on narrow/wide screens, and guest write/read error propagation.
- [x] Run the tests and confirm relevant new behaviors fail.
- [x] Add unobtrusive Malay status/actions, browser install help where needed and a bounded readable web layout. Keep updates manual; never automatically reload an active quiz.
- [x] Implement serialized browser guest transactions and fresh preferences; unsupported locking must fail visibly rather than permit unsafe writes.
- [x] Run PWA, guest and app update regressions. Expected: all pass.
- [x] Commit task-owned changes.

### Task 4: Integration, verification and user preview

**Files:** `.github/workflows/ci.yml`, new `docs/pwa.md`, plan/progress verification records.

- [x] Add Node checks and PWA build to existing CI; document build/preview, exact callback allowlist entries and staged deployment boundaries.
- [x] Run analyze, Node tests, complete Flutter tests, web release build and Android debug build. Expected: pass; report any independently reproduced baseline failure.
- [ ] Use the supported browser control to inspect 360/768/1280 widths, guest end-to-end, refresh/back/forward, offline reopen and two-build update preservation.
- [ ] Inspect connected Supabase configuration tools; add exact local redirects only if supported and verify. Test email flows with a test account if feasible; record access/SMTP blockers precisely and never claim mocked flows are end-to-end.
- [x] Request a fresh whole-change review under the executing-plans skill, fix important findings with failing-first regression tests, then run the appropriate checks.
- [x] Leave the preview server available and report the local URL, verification evidence and remaining external/device limitations.
