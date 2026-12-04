# Service Operations V7–V14 implementation draft

This branch extends the deployed V6 static app with a local shift command center, workforce and scheduling engines, synthetic service-day simulation, role views, CSV/JSON import foundation and an optional Supabase V11 migration. It remains a demonstration draft; see [verification report](docs/FINAL_VERIFICATION_REPORT.md) and [security assessment](docs/SECURITY_ASSESSMENT.md) before any operational use. No live Supabase project or dealership system is connected.

The V6 deployment is recoverable at commit `68148e5b85b11cc51b5deec8fe49a8ef9e7d9e91`.
Static GitHub Pages application. Open index.html or serve with `python -m http.server 8080`. No build required.

## Deploy
Upload this directory to a GitHub repository, enable Pages from main / root. Do not commit operational exports, credentials or actual repair orders.

## Modules
Capacity, dispatch, waiters, email import, appointments, checklist, performance, smart dispatch, shop map, analytics, automation, shared workspace. Priority scores and capacity forecasts are advisory. Configure staffing and bays to match the actual shop. Unknown labor is excluded from forecasts. Local storage is not encrypted; use synthetic data until dealership approval.

## Optional shared workspace
Run schema.sql once in an approved Supabase project using the SQL editor. Disable public signups, provision approved Auth users, insert a board with a UUID and initial payload from a clean export, and insert service_members rows using Auth user UUIDs. Advisors can read; dispatchers and managers can publish. Enter project URL, publishable/anon key, workspace UUID and credentials in Shared workspace. Never use a service-role key. Pull before publishing; publishing uses optimistic version matching. This is manual snapshot synchronization, not real-time collaborative editing. Sign-in tokens are memory-only and expire; sign in again as needed. Local data remains after sign-out. Do not use on shared devices with real records. Validate RLS and concurrency against a test project before production.

## Automation
Reminders refresh while the Automation page is open. Summaries can be copied manually. No background jobs, email sending or DMS integration.

## Tests
`node logic.test.cjs` (six assertions). `node --check logic.js`, `node --check cloud.js`, `node --check upgrade.js`. Browser and live Supabase integration not fully verified.

## Executive dashboard

The dashboard is the default view and follows the supplied Service Operations design. Its queue, technicians, appointments, lane counts, turnaround, and bay utilization read the same local browser data as the existing workflow pages. Add or edit an RO in Repair Orders and return to Dashboard to see the update. The search finds a saved RO by ID, customer, advisor, vehicle, or service and opens its dispatch row. Settings includes the advanced operations tools. Customers are derived from saved repair orders, and local loaner inventory can be added and assigned to open ROs. Empty metrics are shown honestly. The badge says Local Operations because this view does not receive a live dealership feed. An approved shared workspace and vendor integrations remain separate work.

Run `npm test` for unit, browser, and dashboard create-to-display checks. Browser tests require Playwright Chromium (`npx playwright install chromium`).

## Platform frontend refresh

The dashboard, primary navigation, and workflow screens share one responsive shell. The ten sidebar destinations match the supplied reference; advanced operations tools remain under Settings. Repair Orders, Appointments, Dispatch Queue, Technicians, Service Bays, Customers, Loaners, Reports, and Settings use the same header, form, card, and table styles. The sidebar photo is an original generated asset. The browser suite visits every primary and advanced page at desktop and mobile widths and checks for script errors. This is a frontend and local-workflow update; authenticated shared data and vendor services still require configured integrations.
