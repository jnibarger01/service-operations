# Service Operations V7–V14 implementation draft

This branch extends the deployed V6 static app with a local shift command center, workforce and scheduling engines, synthetic service-day simulation, role views, CSV/JSON import foundation and an optional Supabase V11 migration. It remains a demonstration draft; see [verification report](docs/FINAL_VERIFICATION_REPORT.md) and [security assessment](docs/SECURITY_ASSESSMENT.md) before any operational use. A dedicated Supabase project now hosts an optional authenticated team board. The dealership DMS is not connected.

The V6 deployment is recoverable at commit `68148e5b85b11cc51b5deec8fe49a8ef9e7d9e91`.
Static GitHub Pages application. Open index.html or serve with `python -m http.server 8080`. No build required.

## Deploy
Upload this directory to a GitHub repository, enable Pages from main / root. Do not commit operational exports, credentials or actual repair orders.

## Modules
Capacity, dispatch, waiters, email import, appointments, checklist, performance, smart dispatch, shop map, analytics, automation, shared workspace. Priority scores and capacity forecasts are advisory. Configure staffing and bays to match the actual shop. Unknown labor is excluded from forecasts. Local storage is not encrypted; use synthetic data until dealership approval.

## Shared workspace

The deployed app can connect to the dedicated Service Operations Supabase project. In Settings → Shared workspace, an invited user creates an account, verifies the email address, signs in, and opens the team board. The first administrator invitation is provisioned in the project. Every screen uses the same board data; edits to ROs, appointments, technicians, bays, loaners, and settings save to a versioned Supabase record. Realtime notifications trigger a reload. Conflicts retain local edits and require an explicit reload or reviewed publish. Sign out or a page reload clears a loaded team board from the browser; sign in again to reopen it.

The project URL, workspace ID, and publishable key in `shared-sync.js` are public client configuration; no service-role key is in the app. The database enforces membership with RLS and narrow RPCs. The initial schema is in `migrations/002_shared_board.sql`, with verified-email and invitation updates in `003_verified_invitation.sql` and `004_team_invitations.sql`, and security fixes in `005` through `007`. See [setup notes](docs/SUPABASE_SETUP.md) and [security audit and deployment plan](docs/SUPABASE_SECURITY.md). The previous V6 manual snapshot and V11 adapter remain in source for history but are not the active shared-board UI.

## Automation
Reminders refresh while the Automation page is open. Summaries can be copied manually. No background jobs, email sending or DMS integration.

## Tests
`npm test` covers local workflow logic, desktop/mobile navigation, and a mocked authenticated browser save through the shared-board RPC. Anonymous and uninvited database access have been checked against the dedicated project. A verified human session and cross-device live acceptance remain to be completed.

## Executive dashboard

The dashboard is the default view and follows the supplied Service Operations design. Its queue, technicians, appointments, lane counts, turnaround, and bay utilization read the same local browser data as the existing workflow pages. Add or edit an RO in Repair Orders and return to Dashboard to see the update. The search finds a saved RO by ID, customer, advisor, vehicle, or service and opens its dispatch row. Settings includes the advanced operations tools. Customers are derived from saved repair orders, and local loaner inventory can be added and assigned to open ROs. Empty metrics are shown honestly. The badge says Local Operations because this view does not receive a live dealership feed. The shared workspace is available through Settings; a dealership DMS integration remains separate work.

Run `npm test` for unit, browser, and dashboard create-to-display checks. Browser tests require Playwright Chromium (`npx playwright install chromium`).

## Platform frontend refresh

The dashboard, primary navigation, and workflow screens share one responsive shell. The ten sidebar destinations match the supplied reference; advanced operations tools remain under Settings. Repair Orders, Appointments, Dispatch Queue, Technicians, Service Bays, Customers, Loaners, Reports, and Settings use the same header, form, card, and table styles. The sidebar photo is an original generated asset. The browser suite visits every primary and advanced page at desktop and mobile widths and checks for script errors. This is a frontend and local-workflow update; authenticated shared data and vendor services still require configured integrations.
