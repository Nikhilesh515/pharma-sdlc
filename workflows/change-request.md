# Change request

A requested change to existing behaviour that does not come with its own FDS phase.

## Size it first

Use the [feature workflow](feature.md) if any of these is true: more than one module; a new or changed table; a new status or signed action; both web and desktop; it cannot be tested as one slice. Otherwise continue here.

## Steps

1. **Explore** the current behaviour and the nearest pattern, with `file:line`.
2. **Write** `docs/changes/<slug>/change-note.md` ([template](../templates/change-note.md)). **Gate:** get a yes before editing code.
3. **Implement.** Follow the platform's [conventions](feature.md#conventions).
4. **Servers:** ask for the restart.
5. **Test** per [testing](../rules/testing.md): the change, the messages, the blocked cases, and what sits next to it.
6. **Record** the result in the change note; update the knowledge-base page.

If it outgrows the sizing rule on the way, stop and say so.
