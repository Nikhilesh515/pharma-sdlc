# pharma-sdlc

The team's Claude Code workflow for Pharma MES: how work is explored, planned, built, tested and documented. It holds no application code.

## Workspace layout

This repo sits beside the code repos in one workspace folder.

| Folder | What it is |
|---|---|
| `pharma-mes-web/` | Web API: .NET 8, ASP.NET Boilerplate, SQL Server (`aspnet-core/src/`) |
| `pharma-mes-web-ui/` | Web UI: Angular 19 |
| `pharma-mes/` | Desktop app: WinForms, net8.0-windows |
| `docs/` | Plans, phase folders, test results |
| `pharma-sdlc/` | This repo |

## Contents

| Folder | What it holds | Status |
|---|---|---|
| `rules/` | Rules every task follows | written |
| `reference/exploration/` | Survey of the code and tooling, 2026-12-22 (background, not rules) | written |
| `conventions/` | How each platform is built | step 2 |
| `templates/`, `workflows/` | Document skeletons and task flows | step 3 |
| `skills/`, `agents/`, `scripts/`, plugin manifest | Commands and tooling | step 4 |
| `kb/` | Knowledge base and open questions, filled as modules are documented | step 4 |

The `CLAUDE.md` files in the three code repos are partly out of date. Where they disagree with the working tree, the code wins.
