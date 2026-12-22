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
| `conventions/` | How each platform is built: web API, Angular UI, desktop, shared database, e-signature and permissions | written |
| `templates/` | Document skeletons | written |
| `workflows/` | Feature, change request, bug fix, document a module, release | written |
| `skills/` | Commands: `/pharma:start`, `resume`, `explore`, `plan-phase`, `implement`, `test`, `report`, `change-request`, `bug-fix`, `absorb-module`, `build-release` | written |
| `agents/` | API, UI and desktop explorers, plan reviewer, UI tester, step walkthrough, action-recipient wiring | written |
| `scripts/` | Coverage page, step report, document lint | written |
| `kb/` | Module pages and open questions | empty, filled as work happens |

## Set up

From the workspace root, inside Claude Code:

```
/plugin marketplace add ./pharma-sdlc
/plugin install pharma@pharma-sdlc
```

Then:

1. Copy `workspace-CLAUDE.md` to `CLAUDE.md` in the workspace root.
2. Merge `settings.example.json` into the workspace `.claude/settings.json`.
3. Put your test login and machine-specific notes in `CLAUDE.local.md` in the workspace root. It is never shared.

After changing the plugin, run `/plugin marketplace update pharma-sdlc`.

The `CLAUDE.md` files in the three code repos are partly out of date. Where they disagree with the working tree, the code wins.
