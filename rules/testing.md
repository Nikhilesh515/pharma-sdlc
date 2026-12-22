# Testing and evidence

A phase is verified only when both API and UI testing pass. Desktop work is tested in the running desktop app.

## What to cover

Happy path, every validation message, every blocked status transition, permissions (state the user for each result), and the data state each needs.

## Never ship untested

If a path cannot be reached with existing data, ask to seed it, test it, restore it, and prove the restore. If it still cannot be run, mark it **NOT PROVEN** with the reason. Never describe it as verified.

## UI testing

- Navigate once to the application root or login page. Everything after that is clicks.
- No deep URLs, no scripting the DOM to set values or call handlers.
- Read every dialog verbatim and compare it with the FDS string.
- On a local database, complete the flows: save, submit, approve, e-sign.
- On a shared QA database, do not save unless the person allows it.
- On staging, act through the UI only (no SQL or API seeding) and use realistic data names.

## Running tests

- Run every test, including gaps found on the way, then report once. Do not end with "shall I run the rest?".
- When a fix needs a rebuild or restart, keep testing, collect all defects, and fix them in one batch.
- Run suites that share data one after another, not in parallel.
- Approval to seed covers seeding and verifying only. Do not use the seeded data without being asked.
- Delete only files your own run created, after checking creation time and that no row references them.

## Coverage file

`Test-Case-Coverage.md`: totals per suite (cases, PASS, FAIL, OBS/other) matching the results; cases grouped by area as `ID | what it checks | user | verdict`, with client IDs; every non-pass with its reason (product defect or test setup); each known open defect as covered, partially or not covered, with `file:line`; any deviation from these rules. Every executed ID appears once, described from the results records.
