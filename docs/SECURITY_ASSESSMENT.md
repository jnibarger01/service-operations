# Security assessment — 2026-12-04

Status: PARTIAL. Standalone mode is a synthetic demonstration. Browser storage has no authentication or encryption. Role pages are workflow views only and cannot protect actual customer records. Use no actual dealership records in standalone mode.

The optional V11 migration has tenant RLS, role checks, versioned writes and assignment exclusion constraints. Five adapter unit tests pass. No live Supabase project was authorized or tested, so tenant isolation, Realtime policy behavior, Auth provisioning and backup recovery are unverified. The V11 adapter is not yet wired into the app; V6's manual snapshot UI uses its older schema.

The DMS layer has no vendor connection or credentials. CSV/JSON imports validate RO IDs, numeric hours and timestamps; duplicate rows are previewed and skipped. The app still uses inline event handlers and broad localStorage objects, so it needs a frontend security hardening pass before operational data use. No known privileged key is committed; repository scanning is a release gate.

Required next security work: CSP-compatible event handling, strict backup schema validation, authenticated role UI bound to V11 policy, disposable-project RLS and concurrency tests, persistent encrypted offline conflict queue, tested restore, and independent review.
