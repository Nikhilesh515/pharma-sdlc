---
name: start
description: Start new Pharma work and pick the right workflow
argument-hint: "<what needs doing>"
disable-model-invocation: true
---

Paths below are from the workspace root. Read `pharma-sdlc/CLAUDE.md` and the rules it imports if they are not already loaded.

Request: $ARGUMENTS

1. Classify: FDS or new module (`pharma-sdlc/workflows/feature.md`), change request, bug fix, documenting a module, or release.
2. Say which workflow and why, in one line.
3. Check `docs/` for an existing `STATE.md` on this work; if there is one, resume it instead.
4. Follow the workflow from its first stage. Stop at its gates.
