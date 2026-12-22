# Feature work (FDS or new module)

Use for client FDS changes and new features. Stages and gates: [process](../rules/process.md).

**Start of an initiative:** write the master plan ([template](../templates/master-plan.md)) and `STATE.md` ([template](../templates/state.md)) under `docs/<initiative>/`. Phase folders are created one at a time.

| Stage | Do | Output |
|---|---|---|
| 1 Explore | Read the FDS clauses and test cases. Sub-agents map each platform in scope and find the nearest module ([exploring](../rules/exploration.md), [conventions](#conventions)). Verify their claims. | findings |
| 2 Propose | Summarise in chat: scope, tasks, approach, decisions, deviations, what each file will say. **Gate 1** | no files |
| 3 Write | [01-FRS](../templates/01-FRS.md), [02-Implementation-Plan](../templates/02-Implementation-Plan.md), [03-Phases](../templates/03-Phases.md), [04-Test-Plan](../templates/04-Test-Plan.md). **Gate 2** | phase folder |
| 4 Implement | One sub-phase at a time; report changes and divergences; stop. After each, write its [scenario page](../templates/scenario.html). | code |
| 5 Servers | Say what to restart and why. **Gate 3** | |
| 6 Test | API then UI, or the desktop app ([testing](../rules/testing.md)). | evidence |
| 7 Document | [05-Test-Results](../templates/05-Test-Results.md) if warranted, [coverage](../templates/Test-Case-Coverage.md) always, update the master plan, `STATE.md` and the knowledge-base page. | records |

Unresolved questions go to the [open-questions register](../templates/open-question.md). A blocking one stops Gate 2.

## Conventions

Load only those for the platforms in scope: [web API](../conventions/web-api.md), [Angular UI](../conventions/angular-ui.md), [desktop](../conventions/desktop.md), [shared database](../conventions/shared-database.md), [e-signature and permissions](../conventions/esignature-audit-permissions.md).
