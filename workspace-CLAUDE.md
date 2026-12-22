# Pharma MES — workspace

Process and rules: @pharma-sdlc/CLAUDE.md

Before working on a platform, read its file in `pharma-sdlc/conventions/`. Stack notes also live in each repo's `CLAUDE.md`, which is partly out of date: the code wins.

## Repository map

| Path | What it is |
|---|---|
| `pharma-mes-web/` | **API.** .NET 8 / ASP.NET Boilerplate. Source under `aspnet-core/src/`. Its `src/app/features/` is a stale Angular tree, **not** the live UI. |
| `pharma-mes-web-ui/` | **UI.** Angular 19 + ABP + Angular Material. |
| `pharma-mes/` | **Desktop.** WinForms. |
| `docs/` | Analysis, plans, phase folders, results. |
| `pharma-sdlc/` | Workflow, conventions, templates, knowledge base. |

Some repo `CLAUDE.md` files call the repos `ui/` and `aspnet-core/`; the folder names above are the real ones.

## Local environment

- **Database:** `Quest_Updated_Backup` on `.\SQLEXPRESS`, Windows authentication: `sqlcmd -S ".\SQLEXPRESS" -d "Quest_Updated_Backup" -E -s"|" -W -Q "<sql>"`. It carries real analysis data.
- **UI:** `http://localhost:4200`. **API:** `https://localhost:44311`. Both are usually running; do not start a second one.
- **Test login:** in `CLAUDE.local.md`. Tenant blank.

## Current work — FDS V3 changes

| Sub-module | FDS (under `docs/FDSChanges/`) | Route |
|---|---|---|
| Product ROA Number Setup | `Product ROA/V3-FDS(Functional) - Product ROA Number Setup.docx` | `/app/order-cycle/product-roa-number-setup` |
| Product Record Sample Details | `Product Record Sample/V3-FDS(Functional) - Product Record Sample Details.docx` | `/app/order-cycle/product-record-sample-details` |

Test-case workbooks sit beside each FDS. **The FDS is authoritative.** Client IDs: `OM-PRNS-*` (ROA Setup), `OM-PRSD-*` (Record Sample). Master plan: `docs/FDSChanges/ROA-Sample-Details-Implementation-Plan.md`.
