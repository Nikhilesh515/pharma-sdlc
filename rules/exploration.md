# Exploring and analysing

## Before planning or building

1. Find the nearest existing module **on the same platform**.
2. Record its data access, transaction, concurrency, e-signature, permission and UI pattern, with `file:line` evidence, in the plan.
3. Name every deviation in the implementation plan with its reason, and get it approved at Gate 1.

Never carry a pattern from one platform to the other, or from an earlier plan or sibling module, without checking it in the code.

## Evidence

- Cite `file:line`. A claim that a module does something is verified in that module's code.
- Confirm a claim in the working tree before reporting it. A commit in `git log` does not mean the code is on the current branch.
- Verify branch ancestry with the reflog and `merge-base`, not from the branch name.
- Anything read only from code, with no requirement behind it, is tagged `[inferred from code]` and, if it matters, raised as an open question.
- When sources disagree (FDS, code, database, documents), record both and state which is followed and why. For FDS work, the FDS wins.

## Tracing

- **Web:** UI component, its service, API app service, entity, `DbContext` mapping, table.
- **Desktop:** menu item in `frmMain.designer.cs`, its branch in `frmMain.cs`, View, Presenter, Service, Repository, DAL class, procedure (script file or `sys.sql_modules`), table.
- Follow calls to the data access. Stopping one level deep is not a trace.
- For shared tables, check both platforms.

## Sub-agents

- Use Sonnet sub-agents for broad or parallel exploration. Judgement stays in the main session.
- Give each a narrow scope, read-only unless stated otherwise.
- Verify their important claims and counts before relying on them.

## In the running app

Exploring is read-only: read dialog text, then cancel. Never confirm, save, approve or submit. Navigate by clicks, as a user would. Mutations belong to testing.
