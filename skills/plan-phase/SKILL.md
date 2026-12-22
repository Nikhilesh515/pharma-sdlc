---
name: plan-phase
description: Propose and write the four documents for one phase
argument-hint: "<phase>"
disable-model-invocation: true
---

Paths below are from the workspace root. Read `pharma-sdlc/CLAUDE.md` and the rules it imports if they are not already loaded.

Request: $ARGUMENTS

Stages 1 to 3 of `pharma-sdlc/workflows/feature.md`, for one phase only.
1. Explore.
2. Summarise the proposal in chat. **Gate 1: stop for a yes.** Create no files before it.
3. Write the four documents from `pharma-sdlc/templates/`, then have `pharma:plan-reviewer` check them and fix what it finds.
4. Update `STATE.md`. **Gate 2: stop.** Do not implement.
