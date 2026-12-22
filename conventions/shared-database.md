# Shared database: web API and desktop app

One database serves both apps. Writes, approval, both-environment and data-access rules are in [database-and-deployment](../rules/database-and-deployment.md); this file adds the how-to. Paths are relative to the workspace root.

Short names:
- `EFC` = `pharma-mes-web/aspnet-core/src/PharmaSolution.EntityFrameworkCore`
- `CTX` = `EFC/EntityFrameworkCore/PharmaSolutionDbContext.cs`
- `DAL` = `pharma-mes/PharmaPro.DAL`

## Who owns a table

The owner is the platform whose screens create and edit the rows. Nothing enforces this, so establish it before changing anything.

1. Read the `CTX` comment above the `DbSet` or mapping: "Desktop master, read-only here" (`CTX:33034`), "QC setup owns these rows" (`CTX:32662`). No comment proves nothing.
2. Find the creating script: `DAL/Migrations/` or `EFC/Scripts/`. Many older tables have neither.
3. Search for writers on both sides: web repository `Insert/Update/Delete`; desktop `CreateCommand(` in `DAL/Class Files/`, repositories and forms.
4. Many procedures exist only in the database. Search `sys.sql_modules` for the table name (SELECT), and check `sys.triggers`.
5. If both write it, treat it as shared-write and record both writers in the implementation plan.

## Before changing a shared table

- List every reader and writer on **both** platforms in the plan, with `file:line` or procedure name.
- Adding a column: make it `NULL` or give it a default, so the other app's inserts still work.
- Rename, drop, retype or narrow: check the `CTX` mapping, the web LINQ, the desktop DAL classes and every procedure that names the column.
- Web writes to a table the desktop edits: check the desktop's concurrency column (`timestamp`) and renew it, or the desktop cannot see the change. See `DAL/Migrations/2026-10-07_water_parameter_setup.sql`.
- Do not rely on desktop procedure logic from the web. Port it to C#.

## Mapping in EF

- Add a `DbSet` **and** a `modelBuilder.Entity<T>` block. Without the `DbSet` the repository resolves to null (`CTX:1221`).
- EF reads every mapped column. A column mapped but missing in one database fails every read of that table (`pharma-mes-web/CLAUDE.md`, "Database changes").
- Desktop-owned tables: map them, comment them read-only, never write them (`CTX:33069`, `CTX:33143`).
- System-versioned tables: use `IsTemporal` with `UseHistoryTable("<exact name>", "dbo")` and both period columns (`CTX:33147`).
- Copy the history and period names from the live database. They vary: `pl_rack_History` (`CTX:1700`), `pl_water_parameter_history` (`CTX:33151`), period `valid_from` (`CTX:23955`) instead of `ValidFrom`.
- Table with a trigger: declare `HasTrigger` (`CTX:23482`, `CTX:7034`).
- Column maintained by a trigger: do not write it from the API (`CTX:23437`).

## Naming

- New tables: `pl_snake_case`. Always state `ToTable`.
- Column casing is mixed (snake_case and PascalCase). Follow the table you are in, and map differences with `HasColumnName`.
- Never "fix" an existing misspelt or oddly cased name (for example `pl_bactch_activity_log`).

## Where scripts go

The script lives in the repo of the change that needs it, even if the table is the other platform's (`EFC/Scripts/2026-12-08_EsignatureLog_CoSigner.sql` alters `pl_esignature_logs`).

| Change for | New script | Name |
|---|---|---|
| Web | `EFC/Scripts/` | `YYYY-MM-DD_[Feature_]Schema/Seed/Register_Thing.sql` |
| Web, Water Cycle | `EFC/Scripts/WaterCycle/` | same |
| Desktop schema and data | `DAL/Migrations/` | `YYYY-MM-DD_slug.sql` |
| Desktop procedure | `DAL/StoredProcedures/` | `<ProcName>.sql`, one per file, `CREATE OR ALTER` |

- Do not add to `EFC/DbScripts/`, `EFC/Migrations/`, `PharmaSolution.Migrator/sql/`, `aspnet-core/migrations/` or the root of `pharma-mes/`. These are older or side locations; current work is in the folders above.
- `EFC/Scripts/Procedures/` is a byte-exact source of record for `sp_Copy*`; read its `README.md` before touching it.
- Before altering a procedure that exists only in the database, script its current definition into the repo.

## Script skeleton

From `EFC/Scripts/2026-12-22_Qhp_Schema_AdditionalSamplingLink.sql`:

```sql
/*
  YYYY-MM-DD_Thing.sql
  What and why.
  Idempotent. Apply to BOTH UAT databases. Rollback:
      ALTER TABLE dbo.pl_thing DROP COLUMN new_col;
*/
SET NOCOUNT ON; SET XACT_ABORT ON;
GO
IF COL_LENGTH('dbo.pl_thing', 'new_col') IS NULL
    ALTER TABLE dbo.pl_thing ADD new_col BIGINT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_pl_thing_new_col' AND object_id = OBJECT_ID('dbo.pl_thing'))
    CREATE NONCLUSTERED INDEX IX_pl_thing_new_col ON dbo.pl_thing (new_col) WHERE new_col IS NOT NULL;
GO
SELECT COL_LENGTH('dbo.pl_thing', 'new_col') AS new_col;
GO
```

- New table: guard with `IF OBJECT_ID(...) IS NULL` (`DAL/Migrations/2026-10-07_water_parameter_setup.sql:25`).
- Data scripts: wrap in one transaction, guard each insert with `NOT EXISTS`, resolve ids by name, end with a verifying `SELECT` (`EFC/Scripts/2026-12-21_Qhp_Seed_QcHoldBellSteps.sql`).
- Multi-batch scripts: add `:on error exit` and run with `sqlcmd -b -I -f 65001 -i <file>` (`EFC/Scripts/2026-12-21_Qhp_Seed_ModulesAndButtons.sql:2-5`). A rollback does not stop later `GO` batches on its own.
- Without `-f 65001`, non-ASCII text is corrupted. Build critical characters with `NCHAR` (`EFC/Scripts/2026-12-22_Qhp_Seed_SupersededStatus.sql`).

## Apply and verify

1. Get approval for each environment, then run on both UAT databases. Do not store credentials in scripts.
2. Query each database: compare columns (`sys.columns`), history table (`sys.tables.history_table_id`), seeded rows.
3. Re-run once to prove idempotence.
4. Report which databases were changed. Only then deploy the API or desktop build.

A local development database is not one of the two UAT databases.

## Reference, action and notification seeds

- Rows the code reads by name are schema: `pl_combo_value`, `pl_pharma_settings`, `pl_object`, Number Logic, module and control rows.
- A dropdown value also needs its `pl_combo_value_extended` row with `isActive = 1`. A status only resolved by name may not; check how siblings are stored.
- New pages and buttons: seed `pl_module` and `pl_module_control`. Add no profile grants unless approved. A web permission name is read at API start and is never `Pages.*` (`EFC/Scripts/2026-12-21_Qhp_Seed_ModulesAndButtons.sql:3-4`).
- The desktop Water Parameter migration does grant profiles by id (line 82). Do not copy that without approval.
- Workflow steps: seed `pl_order_action` and `pl_ordercycle_action`, guarded by name.
- **Never script `pl_ordercycle_action_recipient`** for UAT or production; the client assigns recipients in the desktop Action Recipient screen. `pharma-mes-web/aspnet-core/src/PharmaSolution.EntityFrameworkCore/Scripts/2026-12-21_Qhp_Seed_QcHoldBellSteps.sql:71` inserts defaults: an existing exception, not a pattern.
- For notification wiring, use the `action-recipient-wiring` agent. Its own seed step must still follow the rule above.

## Pitfalls

- A script that ran without error is not evidence.
- "It works on one database" says nothing about the other.
- The desktop can break from a web script, and the reverse. Test the other app's screen over any altered table.
