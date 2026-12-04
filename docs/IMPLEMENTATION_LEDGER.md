# Implementation ledger

## Discovery — 2026-12-04

- V6 `main` and `origin/main` both pointed to `68148e5b85b11cc51b5deec8fe49a8ef9e7d9e91`; working tree clean; no open PRs.
- Isolated worktree `/home/jacen/projects/.worktrees/service-operations-v7-v14` on `feat/service-operations-v7-v14`. The unchanged V6 main branch is the rollback checkpoint.
- Baseline: `node logic.test.cjs` passed six assertions; `node --check` passed for logic.js, cloud.js, upgrade.js.
- No V7 package found under Documents, Downloads, or projects. Reconstructing from mission requirements.
- V6 architecture: static GitHub Pages HTML plus three scripts, localStorage board, manual Supabase snapshot, schema.sql, one small test. There is no package build, browser test, CI, live cloud validation, or production dataset.

## Milestones

| Version | Status | Evidence | Remaining |
| --- | --- | --- | --- |
| V7 | PARTIAL | Command center, configurable waiter threshold, bay check, backup restore UI, browser smoke | Full parser and restore regression coverage |
| V8 | PARTIAL | Workforce profiles, qualification and exclusive resource checks, 10 engine assertions | Full shift/PTO/equipment UI and persisted recommendations |
| V9 | PARTIAL | Deterministic forecast, promise risk and slot engine | Calibrated delays and broader UI |
| V10 | PARTIAL | Dispatcher, advisor, technician, manager, parts and admin views | Authenticated role binding and full workflows |
| V11 | PARTIAL | Migration, RLS, CAS, adapter and five unit tests | Live project validation and UI integration |
| V12 | PARTIAL | Measured turnaround, promise compliance, CSV and print | Historical trend and duration coverage |
| V13 | PARTIAL | Seeded discrete-minute engine, 7 policies, repeated runs and browser view | Playback, charts and calibrated scenarios |
| V14 | PARTIAL | CSV/JSON mapping, duplicate preview and import UI | Vendor adapters, retry and audit framework |

## Decisions and boundaries

- All dealership data remains local unless an authenticated user explicitly publishes. Synthetic examples are labeled.
- No live Supabase project, actual dealership records, paid resource, DMS credentials, or vendor endpoint was provided.
- Production merge and Pages deployment require authorization after a concrete PR and checks.

## Verification — 2026-12-04

- `node logic.test.cjs`, `node integration.test.cjs`, `node dispatch.test.cjs`, `node simulation.test.cjs`, and `node cloud-v11.test.cjs` passed.
- Chromium desktop and 390px mobile smoke passed for five new views. All ten scripts passed `node --check`; `git diff --check` passed.
- Browser install used Playwright's Chromium fallback for unsupported CachyOS; a pre-existing compatible Chromium binary ran the smoke test.
- No live cloud, DMS, or dealership data was used. Production remains V6.
- Draft PR: https://github.com/jnibarger01/service-operations/pull/1. First CI attempt failed before tests because Playwright 1.58.2 did not support the `ubuntu-latest` runner; pinned Ubuntu 24.04, and run `47354678926` passed all checks at commit `47886e6`.
- Release artifact: `service-operations-v7-v14-draft.zip` in the mission workspace, rebuilt from the final branch commit. This is a source archive, not a production release.
