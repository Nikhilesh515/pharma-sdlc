# Bug fix

1. **Reproduce** it, or show the data and code path that produce it. If you cannot, say so.
2. **Find the root cause** with `file:line`. Check whether the same fault exists in sibling screens and on the other platform.
3. **Write** `docs/bugs/<slug>.md`: symptom, steps, expected (FDS clause if any), cause, proposed fix, affected data. **Gate:** get a yes before editing code, unless the person already asked for the fix.
4. **Add a test** that fails for this fault where the repo has a test project for that layer.
5. **Fix** the cause, not the symptom. Change nothing unrelated; list other faults found.
6. **Test** the fix through API and UI (or the desktop app), and record the result in the same file.
7. **Damaged data** is a separate decision: describe the repair script; run it only with approval.

If the cause is a missing or wrong requirement, switch to a [change request](change-request.md).
