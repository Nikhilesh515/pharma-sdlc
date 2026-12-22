---
name: resume
description: Resume Pharma work from its state file
argument-hint: "<initiative>"
---

Paths below are from the workspace root. Read `pharma-sdlc/CLAUDE.md` and the rules it imports if they are not already loaded.

Request: $ARGUMENTS

1. Read `docs/<initiative>/STATE.md`. If none is named and several exist, list them and ask.
2. Check its claims against the working trees (branch, uncommitted files, files it says were written).
3. Report where things stand, any mismatch, and the next action. Do not cross a gate the state file shows as waiting.
