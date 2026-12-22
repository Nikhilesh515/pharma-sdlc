# Document an existing module

Builds the knowledge base one module at a time. **No code or database changes.**

1. **Pick one module** and say which platforms it lives on.
2. **Explore** with one sub-agent per platform, tracing screen to table ([tracing](../rules/exploration.md#tracing)). Read-only.
3. **Verify** the important claims, counts and message strings in the code.
4. **Compare** web and desktop behaviour, and any FDS.
5. **Write** `pharma-sdlc/kb/<area>/<module>.md` ([template](../templates/kb-page.md)) and add it to `kb/index.md`. Tag anything read only from code `[inferred from code]`.
6. **Register** real unknowns as [open questions](../templates/open-question.md).
7. **Report** defects found; do not fix them.

Re-check a page against the code before relying on it: it records the commit it was checked at.
