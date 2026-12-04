# V7–V14 verification report — 2026-12-04

## Status

This branch is a substantial implementation draft, not a production-ready V7–V14 release. V6 production remains on main at `68148e5b85b11cc51b5deec8fe49a8ef9e7d9e91` pending an authorized, checked merge.

| Version | Classification | Evidence and limitation |
| --- | --- | --- |
| V7 | PARTIAL | Command center, threshold, bay validation, import preview, backup restore UI; import parser, full responsive acceptance and operational workflows need more coverage. |
| V8 | PARTIAL | Profiles and constraint engine; qualifications and workload are basic, and workforce UI lacks full shift/PTO/equipment management. |
| V9 | PARTIAL | Deterministic forecast and priority engine; assumptions omit unrecorded delays and schedule calibration. |
| V10 | PARTIAL | Six role views; standalone mode does not authenticate users or enforce roles. |
| V11 | PARTIAL | Migration, RLS, CAS RPC and adapter unit tests; no live project or integrated UI. |
| V12 | PARTIAL | Local measured turnaround and promise metrics, CSV and print; historical trends and many duration metrics are missing. |
| V13 | PARTIAL | Seeded discrete-minute service day, seven policies, repeated runs; UI lacks playback and detailed charts, scenarios are uncalibrated. |
| V14 | PARTIAL | CSV/JSON contract, mappings, duplicate preview and export; vendor adapters and retry/audit framework are missing. |

## Verification

- Baseline: six V6 logic assertions and three script syntax checks passed.
- New focused tests: integration, dispatch/scheduling, simulation and cloud adapter passed.
- Chromium desktop and 390px mobile smoke passed for command center, workforce, forecast, DMS import and simulation views.
- GitHub Actions validation passed after pinning Ubuntu 24.04; the initial runner failed during browser setup before tests.
- GitHub Pages compatibility is structurally preserved: static root index with relative scripts and no required build.
- Live Supabase authentication, authorization, tenant isolation, concurrency, Realtime and recovery: BLOCKED without an authorized disposable project and integrated V11 UI.
- Live production deployment and smoke: NOT IMPLEMENTED; requires authorized merge after required checks.

## Simulation evidence

A synthetic 10-oil/4-complex-job, two-technician scenario with fixed 30/90 minute services and lunch breaks produced FIFO 80% oil jobs within 60 minutes and 14 completions. Waiter, shortest, earliest-promise, protected-express, dynamic and hybrid each produced 90% oil within 60 minutes, 13 completions and one carryover. These are simulated outcomes, not dealership measurements. The UI scenario uses seeded duration and arrival ranges with 10 repeats and displays variability. No staffing or payroll recommendation can be made from these uncalibrated results.

## Release state

Branch: `feat/service-operations-v7-v14`. Draft PR: https://github.com/jnibarger01/service-operations/pull/1. Final SHA and source ZIP are recorded in the implementation ledger. Deployment: V6 unchanged. See `SECURITY_ASSESSMENT.md` for material limitations and `GUIDES.md` for rollback.
