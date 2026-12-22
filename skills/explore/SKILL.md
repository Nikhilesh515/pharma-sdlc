---
name: explore
description: Explore a Pharma MES area across API, UI and desktop with evidence
argument-hint: "<module or question>"
---

Paths below are from the workspace root. Read `pharma-sdlc/CLAUDE.md` and the rules it imports if they are not already loaded.

Request: $ARGUMENTS

Read-only. Follow `pharma-sdlc/rules/exploration.md`.
1. Decide which platforms are in scope.
2. Dispatch the matching agents in parallel: `pharma:api-explorer`, `pharma:ui-explorer`, `pharma:desktop-explorer`, each with a narrow question.
3. Verify their important claims in the working tree.
4. Report findings with `file:line`, the nearest existing module per platform, conflicts, and what you could not confirm.
