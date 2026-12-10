# Changes

- Added tenant-facing viewing requests on property details, with available-unit selection, future date/time validation, and duplicate-slot prevention.
- Added tenant dashboard viewing history, cancellation, clear confirmation statuses, and automatic status refresh.
- Added owner inquiry details, reply links, status controls, and ownership-checked status updates.
- Added a Tenant Portal link to the signed-in properties page and stored the login role for portal routing context.

## Verification

- Confirmed a tenant can request a viewing and see its status in the tenant dashboard.
- Confirmed an owner can view and update the status of a viewing request.
- `pytest -q tests/test_app.py`: 15 passed; 1 pre-existing registration rate-limit test failed (expected HTTP 429, received 400).
