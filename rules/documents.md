# Writing documents

## Phase folder

`docs/<initiative>/Phase-<N>-<slug>/`, with a master plan one level up.

| File | When | Content |
|---|---|---|
| `01-FRS.md` | always | What it must do, in the client's terms, each requirement traced to its FDS clause. No implementation detail. |
| `02-Implementation-Plan.md` | always | Files, endpoints, DTOs, entities, SQL, UI, build order, decisions, conflicts. |
| `03-Phases.md` | always | Sub-phases, each reviewable and testable on its own, with "done when". |
| `04-Test-Plan.md` | always | How it is proven, mapped to client test-case IDs; what is out of scope. |
| `05-Test-Results.md` | long or failing runs | Otherwise fold the results into `04`. |
| `Step-<n>-Scenario.html` | after each sub-phase or test step | A real-life example in plain language, before and after, what is still open. No code. |
| `Test-Case-Coverage.md` and `.html` | when testing ends | Every case actually executed (see `testing.md`). |

## Rules

- Client FDS and test-case files are read-only. Record discrepancies in `01-FRS.md`.
- Quote UI labels, dialog, validation and success strings character for character. Never paraphrase them.
- Record conflicts with existing behaviour; do not resolve them silently.
- Say things once and link to them.
- Keep the master plan's phase table current.
- HTML is a local file with light and dark themes.

## In code

Comments are one or two lines. Design reasoning belongs in the phase documents.
