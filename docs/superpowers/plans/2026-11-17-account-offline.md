# Account Offline Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Android and PWA accounts can complete bundled objective learning offline and safely sync personal progress without competitive ranking credit.

**Architecture:** An account-bound transactional journal uses the existing offline learning engine and canonical import RPC. Repository adapters preserve online sessions, cache account reads, and route locally-created sessions by persistent ID, independent of connectivity changes. A root lifecycle coordinator retries durable outbox entries and displays pending/retry state.

**Tech Stack:** Flutter/Riverpod, Supabase Flutter 2.16.0, Sembast 3.10.1, sembast_web 2.4.7, path_provider (existing resolved version).

**Spec:** `docs/superpowers/specs/2026-11-17-android-account-offline-design.md` (user approved, extended to PWA).

## Global Constraints

- Preserve guest mode, Android/production PWA auth callbacks, original dirty ABK/leaderboard changes and current 1.5.0+19 checkout.
- Owner is checked before/after async operations; logout never makes one user's journal accessible to another.
- Server computes all XP; offline submissions earn no competitive XP. Reuse UUID on every retry and retain failed submissions.
- Do not change a session's origin after connectivity changes. Never submit an online session through the offline importer.
- No password storage; new login/reset and live ranking/AI require Internet. Offline access requires a previously established local account identity.
- Use existing canonical import receipt protection. Do not expose additional private answer keys or add unauthenticated APIs.

## Review Focus

- Auth changes while a database write or RPC is in flight: no result is returned or credited to a new owner (Task 1/2).
- Server commits but acknowledgement fails: pending item is retried with its original UUID, without double XP (Task 2).
- Refresh while imports are pending: server baseline and local pending attempts cannot double count (Task 2).
- History deletion/reset with unsynced learning: refuse destructive server operations until synced, preserve pending data (Task 2).
- PWA cross-tab/restart and Android cold start: committed learning survives and another account cannot read it (Task 1/3).

### Task 1: Durable account journal

**Files:** create `lib/features/account_offline/data/account_learning_store.dart`, platform database openers and `test/features/account_offline/account_learning_store_test.dart`; modify guest engine only to support withholding provisional XP.

**Interfaces:** `AccountLearningStore extends GuestLearningStore`, constructor `(Database database, String ownerId, String? Function() currentOwner)`; inherited `access<T>(T Function(Map<String,dynamic>), {bool save=false})` is transactional. Additional `clearOwner(Database,String)` deletes only that owner. Record stores version, owner, attempts, sessions, cache and synced IDs.

- [ ] Write and run failing tests: rollback on action failure; stale-owner before/after async DB acquisition; independent owners; reopen persistence; stable attempts/sessions in one commit.
- [ ] Implement transaction-backed journal and conditional platform openers. Pin dependencies without changing existing package versions unnecessarily.
- [ ] Run store and existing guest tests; commit only feature-owned changes.

### Task 2: Offline repositories, read cache and sync

**Files:** create account repository, snapshot codec helpers and sync gateway under `lib/features/account_offline/data/`; tests under `test/features/account_offline/`.

**Interfaces:** `AccountLearningRepository` delegates local quiz operations to `GuestLearningRepository(awardLocalXp:false)`, online operations to existing repositories. `Future<void> synchronize()` imports one stable attempt at a time through the existing gateway, refreshes canonical progress, and acknowledges locally only after that snapshot is saved. Public wrappers implement existing domain repository interfaces; `Future<int> pendingCount()` exposes queue state.

- [ ] RED: quiz completion offline persists and returns XP 0; session survives adapter restart and remains local when Internet returns; online session never becomes offline session.
- [ ] RED: failed import/ack is retained; same ID retried; owner switch blocks sync; canonical progress refresh plus acknowledgement is atomic.
- [ ] Implement cache codecs for topics, progress, history, mistake snapshots/details and analytics. Offline reads merge local attempts by ID with cached canonical data and label pending results.
- [ ] Reject destructive/profile mutations offline or with pending imports; preserve original online behavior otherwise.
- [ ] Run adapter tests with fake domain repositories/gateway plus actual in-memory DB; run related domain/controller regressions; commit.

### Task 3: App integration and lifecycle

**Files:** account providers/listener/notice under `lib/features/account_offline/presentation/`; modify learning repository providers, App root, account cleanup and result notices; integration/widget tests.

**Interfaces:** `accountOfflineRepositoryProvider` is account scoped with current-owner recheck; database is lazy and shared per app. Root listener responds to connectivity, initial account and resumed lifecycle; serializes sync; invalidates learning controllers after successful import. Notice appears only for offline/pending/error learning, with retry and explicit no-ranking copy.

- [ ] RED: signed-in providers select account adapter; guest providers unchanged; mode changes never reuse owner state; no database initialization when signed out.
- [ ] RED: offline signed-in cold start retains cached learning; logout blocks prior account; delete-account clears its journal; app/resume/reconnect retries without overlapping.
- [ ] Implement integration with optional seams so existing tests do not initialize platform databases accidentally. Preserve page navigation and existing browser tab lock.
- [ ] Run widget/controller suites and full Flutter suite, analyzer, formatting and Node PWA tests.

### Task 4: Review, artifacts and release verification

- [ ] Build Android debug and signed release/AAB as existing release configuration allows; build PWA with integrity manifest.
- [ ] Fresh whole-change review covering owner isolation, repeat RPC, snapshots, expiry, native/web startup and all Review Focus cases. Fix important findings with reproducing tests.
- [ ] Verify offline/reconnect using test account (credentials entered by user) on production/staging browser and connected Android if available. Clearly separate automated evidence from unperformed physical checks.
- [ ] Deploy only verified PWA output using existing Vercel workflow; preserve linkage/private files. Android Play submission is a separate final action after reviewable AAB exists.
- [ ] Update docs, record build/hash/testing limitations, commit only owned changes and report remaining user handoffs honestly.
