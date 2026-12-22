---
name: implement
description: Implement the next sub-phase of an approved plan
argument-hint: "<phase or sub-phase>"
disable-model-invocation: true
---

Paths below are from the workspace root. Read `pharma-sdlc/CLAUDE.md` and the rules it imports if they are not already loaded.

Request: $ARGUMENTS

Requires an approved `02-Implementation-Plan.md` and `03-Phases.md`; if missing, say so and stop.
1. Read the plan and only the conventions for the platforms it touches.
2. Build the next unfinished sub-phase only.
3. Report changes and any divergence from the plan, write its scenario page, update `STATE.md`, and stop.
4. If servers need a restart, say which and why, and wait.
