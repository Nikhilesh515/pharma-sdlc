# Database and deployment

## Writes

- SELECT only, on every environment, unless the person approves the write. Approval is per task and per environment.
- Staging is changed through its UI only.
- Never delete from or disable triggers on the e-signature log; it is append-only.

## Schema and reference data

- Changes ship as hand-written, idempotent SQL scripts, not EF migrations.
- Every change goes to **both** UAT databases and is verified there by query, before the API or desktop build that needs it. See `pharma-mes-web/CLAUDE.md`, "Database changes".
- EF reads every mapped column, so a new mapped column or table must exist before the API reaches that database.
- Run script files with `sqlcmd -f 65001 -b`, or non-ASCII text is corrupted.
- Removing a deployed object needs a drop script. Check first whether it was ever deployed.
- Seed workflow actions and cycles if the change needs them; never assign notification recipients, which belong to the client.

## Data access

- **Web API:** EF Core through `IRepository<T>` and LINQ. No stored procedures or raw SQL.
  - Exception 1: `sp_getapplock` for concurrency locks only.
  - Exception 2: Report Center reports, which run stored procedures. This covers reports only.
  - The shared number generator runs `sp_GetAndIncrementSequence` internally. Call the existing service; do not copy the pattern.
  - Existing raw SQL elsewhere is legacy. Do not extend it or cite it as a pattern.
- **Desktop:** View, Presenter, Service, Repository; stored procedures (Dapper where the module already uses it).
