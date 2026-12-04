# Vendor-neutral DMS foundation

`integration.js` accepts CSV or JSON RO arrays, configurable field mappings, validation, duplicate preview and CSV export. Imports require an explicit preview and commit. The standard RO contract is listed in the module. No live DMS adapter or credentials are included.

Potential CDK, Reynolds and Reynolds, Tekion, Dealertrack and scheduling-platform connections require each vendor's approved API documentation, credentials, contractual permission, rate limits and test environment. A future adapter should implement import/export methods for ROs, appointments, availability, labor operation codes, status, parts and customer communication events; validate mapped fields; use idempotency keys and bounded retries; and log each exchange without customer details. No official vendor compatibility has been verified.
