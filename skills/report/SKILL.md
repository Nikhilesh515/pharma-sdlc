---
name: report
description: Write test results and coverage for finished testing
argument-hint: "<phase or run folder>"
disable-model-invocation: true
---

Paths below are from the workspace root. Read `pharma-sdlc/CLAUDE.md` and the rules it imports if they are not already loaded.

Request: $ARGUMENTS

From the results records only; never describe a case from memory.
1. Write `05-Test-Results.md` if warranted, and always `Test-Case-Coverage.md`, from `pharma-sdlc/templates/`.
2. Render: `python pharma-sdlc/scripts/coverage_html.py <md> <html>`.
3. Check counts against the results, then `python pharma-sdlc/scripts/lint_docs.py <folder>`.
4. Update the master plan and `STATE.md`.
