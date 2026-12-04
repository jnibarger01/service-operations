# Architecture

The app is static HTML and plain JavaScript for GitHub Pages. `index.html` holds the V6 board and localStorage persistence; `upgrade.js` extends it with bays and manual cloud snapshot. `operations.js` adds role views, administration, local restore, forecasts and simulation. `domain.js`, `dispatch.js` and `scheduling.js` implement deterministic constraint checks and estimates. `simulation.js` runs seeded synthetic service days. `integration.js` defines vendor-neutral RO CSV/JSON contracts. `cloud-v11.js` is an optional authenticated Supabase adapter; `migrations/001_workspace.sql` provides tenant RLS and versioned writes. Its adapter is not yet wired into the UI.

The role pages in standalone mode are workflow views, not an authentication boundary. Operational use requires approved Supabase deployment, live policy validation and a UI that uses its authenticated adapter. V6's legacy manual snapshot feature is separate from the V11 migration.

Estimates assume recorded resources and durations. Simulation results are synthetic and must be calibrated to measured local operations before staffing decisions.
