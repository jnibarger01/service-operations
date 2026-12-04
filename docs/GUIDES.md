# Local demonstration guides

## Administrator

Serve the repository with `python -m http.server 8080`; use synthetic records only. In Administrator, set waiter and update thresholds. Download a backup before restoring. Restore validates a JSON object with RO, appointment and capacity structures, then requires confirmation. Browser localStorage is not an operational backup service.

## Dispatcher

Use Command center for current overdue waiters and promise risk. Add ROs in Dispatch, set full date and time promises, configure technician profiles in Workforce and inspect Forecast. Shop map blocks an occupied bay. Forecasts are advisory and assume known resources and no unrecorded delays.

## Advisor

Advisor lists open ROs, blockers and a draft status message. Review the draft and contact the customer through approved channels; logging an update does not send a message.

## Technician and parts

Technician shows assigned local work and status controls. Parts records local readiness. Standalone pages do not enforce identity or department permissions.

## Simulation

Set synthetic staffing, oil changes, complex jobs and seed. Run ten repeats per policy. Read means and ranges together. Quality control and checkout are included in each completed job.

## Deployment and rollback

GitHub Pages serves the repository root from the authorized deployment branch. Run the validation workflow and browser smoke test before merging. Preserve V6 at commit `68148e5b85b11cc51b5deec8fe49a8ef9e7d9e91`; rollback by redeploying that commit through the repository's normal checked workflow. Export local browser data before changing app versions. No live Supabase rollback is provided because the migration has not been applied to a project.
