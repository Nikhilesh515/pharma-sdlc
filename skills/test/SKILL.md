---
name: test
description: Test the current phase or change through API and UI
argument-hint: "<phase, change or bug>"
disable-model-invocation: true
---

Paths below are from the workspace root. Read `pharma-sdlc/CLAUDE.md` and the rules it imports if they are not already loaded.

Request: $ARGUMENTS

Follow `pharma-sdlc/rules/testing.md` and the test plan.
1. Confirm the servers or desktop app are up; if not, ask.
2. List data writes needed and get approval before making them.
3. API pass, then UI pass (use `pharma:ui-tester` for long web runs).
4. Restore data, then report once: passed, failed, NOT PROVEN, and why.
