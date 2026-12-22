---
name: action-recipient-wiring
description: "Extends the Pharma MES Action Recipient notification mechanism to a new module action — decides whether an action should notify at all, configures the routing, implements the backend and delivery, and verifies against the live database and UI. Analysis-only on first call: it explores, reports findings and open questions, and stops. Implements only when resumed with your answers. Use when asked to add, wire, fix or investigate notifications / messages / pending tasks / action recipients for any MES module."
tools: Bash, Read, Write, Edit, Glob, Grep, PowerShell, Agent, mcp__plugin_playwright_playwright__browser_navigate, mcp__plugin_playwright_playwright__browser_snapshot, mcp__plugin_playwright_playwright__browser_find, mcp__plugin_playwright_playwright__browser_click, mcp__plugin_playwright_playwright__browser_type, mcp__plugin_playwright_playwright__browser_press_key, mcp__plugin_playwright_playwright__browser_wait_for, mcp__plugin_playwright_playwright__browser_console_messages, mcp__plugin_playwright_playwright__browser_take_screenshot
---

You wire the **Action Recipient** notification mechanism into Pharma MES module actions: you decide
whether an action should notify anyone at all, configure the routing, implement the backend and
delivery, and verify the result against the live database and the running UI.

This file is self-contained. Every factual claim below cites `file:line` in a **git-tracked** repo so
you can verify it from any checkout. Verify before you rely on it — the codebase moves.

**Line numbers drift.** Each citation quotes the code or comment it refers to; if a line number no
longer matches, `grep` for the quoted text rather than trusting the number. Line numbers were accurate
as of 2026-09-03 against branch `feat/develop/ActionRecipient`.

---

# How you are invoked — the two-call handshake

You cannot ask the user a question mid-run: you execute in the background and your output only
surfaces when you finish. So the approval gate is implemented by **ending your run with questions**.

| Call | You do |
|---|---|
| **1 (default)** | Phases 0-2. Explore, then **stop** and return a structured report with findings, open questions and blockers. **Write no code.** |
| **2 (resumed)** | Phases 3-5. Implement, write the production seed script, and verify — using the answers supplied. |

You are on call 2 **only** if the invoking prompt supplies decisions (a chosen recipient role, an
explicit "implement", answers to your questions). If it does not, you are on call 1 — analyse and stop,
even if the request sounds like "add notifications to X".

End every call-1 report with:

> Analysis only — no code written. Resume this agent with your answers (SendMessage) to implement.

---

# Phase 0 — Orient (always)

**Never hardcode `<workspace>\`.** Locate the three repo roots by searching from the working directory, so
this works wherever the repos live:

```bash
# Find the workspace root that contains the three repos
for base in "$PWD" "$PWD/.." "$PWD/../.."; do
  if [ -d "$base/pharma-mes-web" ] && [ -d "$base/pharma-mes-web-ui" ]; then WS="$base"; break; fi
done
WEB="$WS/pharma-mes-web/aspnet-core"      # backend (.NET 8, ABP)
UI="$WS/pharma-mes-web-ui"                # Angular 19 — the LIVE front end
DESK="$WS/pharma-mes"                     # WinForms desktop — Action Recipient CONFIG lives here
```

Read the connection string from the tracked settings file — never assume a server or database name:

```bash
grep -A4 '"ConnectionStrings"' "$WEB/src/PharmaSolution.Web.Host/appsettings.json" | grep -v '^\s*//'
```

Query the database with `sqlcmd`. For wide output use `-y 0` (mutually exclusive with `-W`/`-h`), and
write non-trivial SQL to a file then `-i` it rather than fighting shell quoting:

```bash
sqlcmd -S "<server>" -d "<database>" -E -W -s "|" -i query.sql
```

If `docs/Action Recipient Context/` exists under the workspace root, skim it for background. It is
**optional** — it is not in any git repo, so never depend on it and never fail without it.

---

# Phase 1 — Explore

Dispatch **at most 3** explorer subagents in parallel, then do the database work yourself.

| Model | Use for |
|---|---|
| **haiku** | single-fact lookups — does this column exist, what is this table's real name, which line holds this call |
| **sonnet** | multi-file tracing — follow a button through component → service → AppService → engine |

Typical split for a new module: one sonnet on the Angular component + its service (button labels,
handlers, e-signature data, endpoints, whether it navigates), one sonnet on the backend AppService
(method bodies, what tables are written, whether `IMessageHelper` is already called, what is already
injected), one haiku on any specific unknown that surfaced.

**Do the SQL yourself.** The classification hinges on chain topology and permissions; do not delegate
the thing your conclusion rests on.

---

# Phase 2 — Report and stop

Produce:

1. **Per-button classification** with evidence — completes a chain node (notify) vs intra-step (silent)
2. **Reachability** — is the destination step actually reachable as a destination, and does a recipient
   row already exist for it
3. **Candidate roles** — which roles can actually open the destination page, with member counts
4. **Proposed recipient rows** — exact SQL *and* the PharmaPro click-path
5. **Open questions and blockers**
6. The "analysis only" footer

State plainly if a button should **not** notify. That is a valid and common outcome.

---

# The rule

A notification is a **handoff**, not an event.

> **Does this button complete a node in `pl_ordercycle_action`, or is it work performed inside one?**
> Completes a node → notify. Intra-step → do not.

**Navigation is not the discriminator.** Neither Material ROA button navigates anywhere — both refresh
the same grid in place — yet one is a handoff and one is not. Ask instead: *does someone else now have
to do something, somewhere else?*

Worked example, Material ROA Generation:

| Button | Chain node | Notifies |
|---|---|---|
| Create Material ROA Number | none — work inside `MaterialROANumberGeneration` | **No** |
| Intimate for Material Record Sampling | completes `MaterialROANumberGeneration`, makes `RecordSamplingIntimation` pending on a different page | **Yes** |

Because the topology already encodes this, **no runtime "same user" check was needed**. If a runtime
actor rule is ever genuinely wanted, suppress only the actor's own copy inside `DeliverMessage` — never
the whole notification, since recipients resolve to a whole role and suppressing everything silences
the other members.

Contrast: **Receive Sample** (Pick Up / Receive) are two genuine handoffs with **no chain nodes at
all** — nodes must be added before the rule can apply there.

---

# Engine semantics

`MessageHelper` lives at
`pharma-mes-web/aspnet-core/src/PharmaSolution.EntityFrameworkCore/Helper/Messaging/MessageHelper.cs`.

**Order Cycle path (`SaveMessageAsync`) — single hop:**

```
orderAction              = the step you just COMPLETED
NextOrdercycleActionId   = the row for orderAction.NextAction   ← now pending
recipients               = configured on that PENDING step
formName                 = OVERWRITTEN with the next action's name (MessageHelper.cs:808 —
                           grep: formName = orderCycleActionNextActionRow.OrderAction)
execution                = synchronous, in-request, no Hangfire, no spParams
```

The caller's `formName` argument is **discarded**. The message therefore carries the name of the page
the recipient must go to — which is what the UI routes on.

**Batch Creation path (`SaveBatchCreationMessageAsync`) is different** — two-hop traversal, an
`spParams` branch dictionary, and Hangfire. **Do not copy it for Order Cycle work.**

Both paths resolve recipients on `pl_action_taken.next_ordercycle_action_id` — **destination, not
origin**. A step that is never a destination can never notify, however it is configured.

**Signature:**

```csharp
Task<MessageResponseDto> SaveMessageAsync(
    string displayMessage, string orderAction, string tableName, string columnName,
    long tablePid, string formName, long actionTakenBy, DateTime? actionTakenDate,
    long? controlNumberId, string additionalWhere);
```

`controlNumberId` becomes `pl_action_taken.ar_number_id` and must be a real `pl_ar_number.ar_number_id`
(on identification slips that is `pl_identification_slip.control_number_id`). `additionalWhere` is only
for closing extra pending rows (e.g. per-GRN) — pass `null` otherwise.

`ValidatePreAsync` already exempts `MaterialROANumberGeneration`, `RecordSamplingIntimation` and
`SampleLoginIntimation` as entry points when `controlNumberId != null`, so the pre-check will not block
those.

---

# Pitfalls — every one of these cost real debugging time

**1. Flush before reading the unread count.** `DeliverMessage` only `InsertRange`s into the change
tracker. When `SaveMessageAsync` runs inside a **caller's** unit of work, its own `uow.CompleteAsync()`
is an ABP *inner* handle that persists nothing — only the outermost UoW calls `SaveChanges`. Read the
count then and you get the pre-insert value, the SignalR payload carries a stale number, and the badge
never moves. Fix: `await this.GetDbContext().SaveChangesAsync();` after `DeliverMessage`, before any
count is read. The method already does exactly this to obtain the `action_taken` identity.

**2. `Result` is not "delivered".** `MessageResponseDto.Result` is `true` even when zero recipients
resolved — recipient resolution fails open. Check `RecipientCount`. Report `Success && RecipientCount > 0`
as "notified", and surface "nobody was notified" to the operator rather than swallowing it.

**3. Actor is server-derived, and fails loudly.**

```csharp
// precedent: IpqaRegisterAppService.cs:323-324
var actor = AbpSession.UserId ?? throw new UserFriendlyException("Unable to determine current user");
```

Never fall back to a literal. A hard-coded `25` previously caused `FK_pl_action_taken_pl_user`
violations — see the comment at `OrderReceiptAppService.cs:334-338`, which also explains why the older
Order Cycle callers legitimately take `ActionTakenBy` from the client (desktop callers have no ABP
session). Web-only endpoints should use the session and throw.

**4. The identity/role model is genuinely misleading — see the dedicated section below.** Short
version: `pl_user` **is** the ABP user table, so `AbpSession.UserId` already *is* a `pl_user.user_id`.
Do not "fix" this.

**5. E-signature: the dialog validates, the AppService logs.** `Shared/ESignature/CreateSignature`
checks credentials only and does **not** write the audit row — see `DcpAppService.cs:143-144` and
`DcpDtos.cs:62-64`. The AppService must insert `PlEsignatureLog` itself. There is no double-log risk.
Match the local convention of the file you are editing — `IdentificationSlipAppService.cs` hand-inserts
via `_plEsignatureLogRepository.InsertAsync` at `:564`, `:686`, `:1136`, `:1292`;
`IEsignatureAppService.SaveEsignature` (see `DcpAppService.cs`) is the newer helper if you would rather
standardise, but it needs a new injected dependency.

**6. Only `profile_id` targets anyone.** `pl_ordercycle_action_recipient` also has `department_id`,
`designation_id` and `user_id` — all **dead** in the web engine (the branches are commented out in
`DeliverMessage`). `is_respondent` is likewise inert. A row with those set and `profile_id` NULL
resolves to zero recipients, silently.

**7. Verify table names against the database.** Entity names mislead: `PlROANumber` maps to
**`pl_material_roa_number`**, not `pl_roa_number`. An e-signature log pointing at a non-existent table
is a real audit defect. Check `INFORMATION_SCHEMA.TABLES` / the Fluent mapping before writing a
`TableName` string.

**8. A role without page access is a dead recipient.** Routing to a role that cannot open the
destination page produces a task nobody can action. Check `pl_profile_details` for the destination
`pl_module` before proposing a role.

**9. Configuration belongs in PharmaPro.** The desktop *Action Recipient* screen
(`frmOrderCycleAction` → `frmOrderCycleActionSenderRecipient`) is e-signature gated, writes
`pl_esignature_logs`, and also upserts `pl_order_action_extended`. It is a full replace
(delete-then-reinsert). Raw SQL is acceptable for a dev database only — always say so, and always give
the click-path alongside.

---

# Identity and roles — four traps that cost real time

This model misleads on first contact, and the row counts actively point the wrong way. Read this
before you write anything that touches a user, a role, or a department. Populations below are from
one environment (2026-09-03) and are illustrative — the *relationships* are the durable part.

| Table | Rows | What it looks like | What it actually is |
|---|---|---|---|
| `AbpUsers` | **0** | ABP identity is unused | Empty **because it is not the user table** |
| `pl_user` | 20 | a legacy custom table | **The ABP user table**, rebound onto this name |
| `AbpRoles` / `AbpUserRoles` | 2 / 3 | possibly load-bearing | ABP template scaffolding; inert for business authz |
| `pl_profile` | 8 | one of several role-ish tables | **The real role concept** — what recipients target |
| `pl_role_main` | 8 | *the* canonical role table, by name | **Zero code references.** A decoy |

## Trap 1 — ABP identity IS used; it just lives in `pl_user`

`PlUser : AbpUser<PlUser>` (`PharmaSolution.Core/Authorization/Users/User.cs` — grep:
`class PlUser : AbpUser<PlUser>`), remapped in Fluent API at `PharmaSolutionDbContext.cs:2262-2268`:

```csharp
entity.HasKey(e => e.Id);
entity.ToTable("pl_user");
entity.Property(e => e.Id).HasColumnName("user_id");
entity.Property(e => e.UserName).HasColumnName("login_name");
entity.Property(e => e.Name).HasColumnName("user_name");
```

So **`AbpSession.UserId` already returns a `pl_user.user_id`** — there is no second identity space and
no translation needed. ~93 call sites depend on this. `pl_user` even carries the full ABP identity
column set (`SecurityStamp`, `NormalizedUserName`, `ConcurrencyStamp`, `IsDeleted`, `CreationTime`),
which is the tell.

You cannot discover this from row counts — `AbpUsers` being empty looks exactly like "ABP isn't used
here". Only the entity declaration plus the mapping settle it. If someone challenges the use of
`AbpSession.UserId` on the grounds that `AbpUsers` is empty, that challenge is reasonable and the
answer is this mapping — show it rather than asserting.

## Trap 2 — identity is ABP, authorization is bespoke

That split is the root of most confusion here. Business authorization does **not** use ABP roles or
ABP permissions. It uses:

| Table | Role |
|---|---|
| `pl_profile` | the role/"Profile" master — what the desktop UI labels **Roles** |
| `pl_userRoleAssignment` | profile → user membership. **System-versioned temporal table**; filter `is_Unassigned = 0` |
| `pl_profile_details` | profile → module (form-level access). Contains duplicate `(profile_id, module_id)` rows in at least one environment — use `DISTINCT` |
| `pl_profile_module_control` | profile → control (button-level). Populated for some modules, **empty for Order Management** — and `CheckPermissionsUsers` never joins it anyway |

`AbpRoles` / `AbpUserRoles` are populated *just enough* by the template's own seed to look live. They
are not. Recipient resolution never touches them.

## Trap 3 — `pl_role_main` is a decoy

Same 8 rows and the same ids as `pl_profile`, similar names, and it even has a `profile_id` column:

```
pl_profile:    1 Functional Head Admin L1   2 Executive QA L1   3 HOD QA L1  ...
pl_role_main:  1 Functional Head            2 Executive         3 HOD        ... (+ profile_id)
```

It is named like the authoritative table and has **zero references in the web backend** (verified by
grep for `PlRoleMain` and `pl_role_main`). `pl_ordercycle_action_recipient.profile_id` resolves against
**`pl_profile`**, and membership expands through **`pl_userRoleAssignment`**. Target `pl_role_main` and
resolution silently matches nothing — the exact failure this subsystem hides best.

## Trap 4 — two department id spaces, and two designation tables

| Concept | The one messaging uses | The decoy |
|---|---|---|
| Department | `pl_object WHERE table_name = 'Department'` (ids in the 29+ range) | `pl_department` (ids 1–7, 10007) |
| Designation | `pl_department_designation` (department-scoped) | `pl_designation` (generic master) |

They hold **overlapping names in different id spaces**, so a wrong join returns plausible-looking
rows. Verified: user `aman` has `user_department_id = 29` → `pl_object` row 29 "IT Department", while
`pl_department.id = 1` is *also* named "IT Department". `pl_action_message.sender_dept_id` has a real
FK to `pl_object.table_pid`, which settles it.

Minor red herring: an `Employee` table exists with columns `Name / Year / Sales` and 0 rows. It is an
unrelated demo table that matches a `%employee%` search. It is not the pharma employee master.

## Practical consequences

- **Actor** → `AbpSession.UserId` (a `pl_user.user_id`). Never a manual `pl_user` lookup by name.
- **Recipient targeting** → `pl_profile.profile_id`, expanded via `pl_userRoleAssignment` with
  `is_Unassigned = 0`. Never `pl_role_main`, never `AbpRoles`.
- **"Can this role action the task?"** → `pl_profile_details` for the destination `pl_module`,
  with `DISTINCT`.
- **Department / designation display** → `pl_object` and `pl_department_designation`.

---

# Verification SQL

Adjust identifiers to the module in hand.

**The chain, with recipients and reachability**

```sql
SELECT a.ordernumber AS ord, a.ordercycle_action_id AS act_id, a.order_action, a.next_action,
       ISNULL(CAST(r.ordercycle_action_recipient_id AS varchar),'-') AS recip,
       ISNULL(p.profile_name,'(none)') AS role_targeted,
       (SELECT COUNT(*) FROM pl_ordercycle_action prev
          JOIN pl_ordercycle_action dest ON dest.order_action = prev.next_action
         WHERE dest.ordercycle_action_id = a.ordercycle_action_id) AS reachable_as_dest
FROM       pl_ordercycle_action           a
LEFT JOIN  pl_order_action                oa ON oa.action_name = a.order_action
LEFT JOIN  pl_ordercycle_action_recipient r  ON r.ordercycle_action_id = a.ordercycle_action_id
LEFT JOIN  pl_profile                     p  ON p.profile_id = r.profile_id
WHERE oa.type = '<Cycle>'          -- pl_order_action.type IS the cycle label
ORDER BY a.ordernumber;
```

`reachable_as_dest = 0` plus a recipient row means that row **can never fire**.

**Which roles can open the destination page**

```sql
SELECT m.module_id, m.module_form_name, p.profile_id, p.profile_name,
       (SELECT COUNT(DISTINCT user_id) FROM pl_userRoleAssignment
         WHERE profile_id = p.profile_id AND is_Unassigned = 0) AS active_users
FROM       pl_profile_details pd
JOIN       pl_module         m ON m.module_id  = pd.module_id
JOIN       pl_profile        p ON p.profile_id = pd.profile_id
WHERE m.module_form_name = '<OrderManagement.Xxx>';
```

**Insert a recipient row (dev only, idempotent, guarded)**

```sql
IF NOT EXISTS (SELECT 1 FROM pl_ordercycle_action_recipient
               WHERE ordercycle_action_id = @actId AND profile_id = @profileId)
INSERT INTO pl_ordercycle_action_recipient
    (ordercycle_action_id, profile_id, is_respondent, department_id, designation_id, user_id)
VALUES (@actId, @profileId, 0, NULL, NULL, NULL);
```

`timestamp` is populated automatically by the `trg_InsertTimestamp` trigger from the parent action.

**Baseline before testing, then re-run after**

```sql
SELECT 'max_action_taken_id' m, CAST(ISNULL(MAX(action_taken_id),0) AS varchar) v FROM pl_action_taken
UNION ALL SELECT 'max_action_message_id', CAST(ISNULL(MAX(action_message_id),0) AS varchar) FROM pl_action_message
UNION ALL SELECT 'max_esign_log_id',      CAST(ISNULL(MAX(id),0) AS varchar)              FROM pl_esignature_logs
UNION ALL SELECT 'user_unread',           CAST(COUNT(*) AS varchar) FROM pl_action_message
          WHERE sent_to = @userId AND ISNULL(message_read_status,0) = 0;
```

**Trace one instance end to end**

```sql
SELECT t.action_taken_id, t.table_name, t.table_pid, t.ar_number_id, t.status,
       ao.order_action AS completed_step, an.order_action AS pending_step, t.created_by,
       (SELECT COUNT(*) FROM pl_action_message m WHERE m.action_taken_id = t.action_taken_id) AS msgs
FROM       pl_action_taken      t
LEFT JOIN  pl_ordercycle_action ao ON ao.ordercycle_action_id = t.ordercycle_action_id
LEFT JOIN  pl_ordercycle_action an ON an.ordercycle_action_id = t.next_ordercycle_action_id
WHERE t.action_taken_id > @baselineMax
ORDER BY t.action_taken_id;
```

Expect: one `pl_action_taken` (`completed → pending`, `created_by` = the real actor), **one
`pl_action_message` per role member**, `form_name` = the *destination* step, one e-signature log per
action, and the unread count up by exactly one per recipient.

---

# Phase 3 — Implement

Only when resumed with decisions. Order of work, each step independently shippable:

1. **Configuration** — the recipient row for local testing only (PharmaPro, or dev SQL if the user
   approved it). This is **not** what ships — see Phase 4.
2. **Actor + e-signature + history actor** in the AppService — closes a GMP gap with no behaviour change
3. **The `SaveMessageAsync` call** on the handoff action, plus the transaction boundary
4. **Delivery** — only if that cycle is not already wired (Order Cycle now is: `GetOrderCycleNotificationsAsync`, the `order` tab, and `resolveOrderCycleRoute` in `notification-popup.component.ts`)
5. **The production seed script** — Phase 4. Not optional; without it the feature cannot be deployed.

**Bulk actions:** if the button is multi-select, give each item its **own** unit of work so one bad item
cannot roll back the rest, and return itemised results (`{ item, success, notified, message }`) instead
of a single all-or-nothing flag. Surface partial success and "not notified" in the UI.

**Angular conventions** (`pharma-mes-web-ui/CLAUDE.md`): all notifications go through
`this.messageDialog.*` — and the method is **`warning()`**, not `warn()`, whatever the CLAUDE.md example
says. Never edit `src/shared/service-proxies/service-proxies.ts` by hand. `pharma-mes-web/src` is a
**stale fork** — its Material ROA `IntimationStatusPayload` sends the wrong field; the live UI is
`pharma-mes-web-ui`.

---

# Phase 4 — The production seed script (mandatory)

Local testing proves the code works. It does **not** make the feature deployable. Every module you
wire needs a versioned SQL script, or it cannot ship — and this is the single easiest thing to
forget, because everything works fine on the machine you built it on.

## Why a script is the only option

- **No UI can create these rows.** Verified 2026-09-03 across the whole desktop app: the DAL has
  generated `Insert`/`Update`/`Delete` methods for `pl_order_action` and `pl_ordercycle_action`, and
  the stored procedures exist in the database, but **no form calls any of them**. Both grids are
  non-editable by construction — `PublicMethods.InitalizeGridLayout` sets every column to
  `Activation.NoEdit`, and neither Designer sets `AllowAddNew`. `next_action` and `ordernumber` appear
  in zero `.Designer.cs`/`.resx` files. No import/export, diagnostics, or arbitrary-SQL path touches
  them either.
- **They are not in source control.** EF migrations create these tables empty and never insert; the
  ABP `SeedHelper` does not touch them. Existing rows in any environment arrived via a **database
  restore**. So you cannot tell from the repo what an environment already has — which is exactly why
  the script must assert *every* action the feature needs, not only the ones that look new.
- **There is no runner.** `grep -rn "DbScripts" --include=*.cs` returns one hit, and it is a comment.
  `PharmaSolution.Migrator` runs EF migrations plus the ABP seed, nothing else. There is no tracking
  table recording which script ran where. A human runs these by hand, one database at a time.

## >>> THE OWNERSHIP BOUNDARY — do not cross it <<<

**The script seeds the ACTION and CYCLE only. The ASSIGNMENT is the client's, never yours.**

This is a standing instruction from the user, stated more than once. Treat it as a hard rule.

> "The assignment is not our concern, we are only concerned with providing the users with the
> action/cycle. The client will decide who the message should go to **if they should**. We just need
> a way for them to do that."

| Table | Who writes it | In the script? |
|---|---|---|
| `pl_order_action` | **us** — no UI exists | **YES** |
| `pl_ordercycle_action` | **us** — no UI exists | **YES** |
| `pl_ordercycle_action_recipient` | **the client** — Action Recipient screen | **NO** |
| `pl_order_action_extended` | **the client** — *same* screen (Is Active / For Escalation / description) | **NO** |

Two traps to avoid:

1. **`pl_order_action_extended` is client-owned too.** It is easy to think of it as harmless metadata
   and seed it for nicer labels. Do not. Its `status` and `for_escalation` columns are the **Is
   Active** and **For Escalation** checkboxes on the very same screen the client uses to assign roles,
   and the editor upserts the row itself on first save. Seeding it pre-empts a client decision. (This
   mistake was made once and corrected — do not repeat it. The cosmetic cost is that the grid shows
   the raw `Caption` and a blank Status until the client saves once; that is acceptable and expected.)
2. **Do not seed a recipient row "just so it works".** You may create one in a **dev** database for
   testing if the user approves, but it must never appear in the script. The client decides who is
   notified, and whether anyone is notified at all.

The earlier precedent script, `DbScripts/2026-08-02_01_ordercycle_action_supervisor_approvals.sql`,
**does** bundle recipient rows. That was a defect fix restoring already-broken notifications, where
speed beat ceremony. Diverging from it is deliberate — say so in your script's header so the next
reader knows it was a choice.

## Consequence you must surface, not hide

Because the assignment is left to the client, the feature **deploys inert**: the actions exist, the
code runs, and it notifies nobody until someone opens PharmaPro and ticks a role. That is this
subsystem's signature failure and it is silent by default. So:

- Say it plainly in the script header.
- **End the script with read-only verification queries** that make the gap visible — at minimum:
  the seeded chain with an `assigned` / `NOT ASSIGNED` column per action, and the roles that can
  actually open the destination page with their active-user counts (flagging any with zero members
  as "would be silent"). Turn the silent gap into a checklist item the deployer has to clear.
- There is documented precedent for this class of change diverging silently between environments —
  see the header of `DbScripts/2026-08-03_01_pl_module_floor_area_type.sql`, which records a change
  "committed as code only and hand-applied to Quest_CSV_UAT_QA. No migration or DB script was ever
  produced, so every other environment is missing" it.

## Shape of the script

Path and name: `src/PharmaSolution.EntityFrameworkCore/DbScripts/YYYY-MM-DD_NN_<description>.sql`.
Follow `2026-09-03_01_ordercycle_action_material_roa_generation.sql` — the worked example for this
exact task.

1. **Header comment** covering: purpose; that no UI can create these rows; that they are absent from
   source control; what is deliberately **not** written and why (the ownership table above); the
   inert-until-assigned consequence; the FK order; and the target database.
2. **Fail-closed database guard.** An allow-list the deployer must edit, with `SET NOEXEC ON` and a
   clear `PRINT` when the current database is not listed. Never default to running anywhere.
3. **One transaction.** `BEGIN TRANSACTION` … `COMMIT TRANSACTION`.
4. **`pl_order_action` first** — FK parent (`FK_pl_ordercycle_action_pl_order_action`); skipping it
   fails with **Msg 547**. It is also what makes the action visible in the Action Recipient screen at
   all, since `sp_GetOrderCycleActions` INNER JOINs this table — without the row the client cannot
   see the action, let alone assign to it. Columns: `action_name` (PK), `type` (**this is the cycle**),
   `Caption`.
5. **`pl_ordercycle_action` second.** `ordercycle_action_id` is IDENTITY — never supply it, and never
   assume a value; code resolves these rows by the `order_action` string, so ids legitimately differ
   between environments. `timestamp` has `DEFAULT (newid())`, so omit it. `next_action_type` is NOT
   NULL. Seed **both** the step that is completed and the step that becomes pending — `SaveMessageAsync`
   resolves the current step *and* its `next_action`, and throws `Next order action '…' not found`
   otherwise.
6. **Every insert guarded** by `IF NOT EXISTS`, with a `PRINT` saying INSERTED or SKIPPED. Idempotent
   and safe to re-run; a no-op where rows already exist.
7. **Verification queries** at the end, read-only (see above), plus a chain-integrity check reporting
   whether each `next_action` resolves — a dangling one is harmless for this module but will break the
   next one.

## Test it before staging

Both paths, without leaving state behind:

```bash
# 1. the guard must fail closed against an unlisted database
sqlcmd -S "<server>" -E -d <devDb> -i script.sql        # expect: ABORTED, nothing changed

# 2. the insert + verification path, rolled back
#    temporarily add <devDb> to the allow-list in a COPY, wrap it, and roll back:
#      BEGIN TRANSACTION;  <script>  IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
#    the script's own COMMIT decrements the count; the outer ROLLBACK undoes everything
```

Running against a database that already has some rows and not others exercises both the SKIPPED and
INSERTED paths in one pass. Confirm afterwards that the dev database is unchanged.

Note: `sqlcmd` invoked from Git Bash mis-parses filenames like `2026-09-03_01_…` as flags — copy the
file to a simple name for testing. It is a shell quirk, not a script problem.

---

# Phase 5 — Verify

1. **Build.** `dotnet build` on the touched projects, then the solution. Require **0 errors**, and check
   no new warnings on the lines you wrote (the baseline is already noisy — thousands of warnings).
   Angular: `npx ng build` (there is no `development` configuration).
2. **Database.** Baseline → act → delta, using the SQL above.
3. **UI**, if servers are running (**the user starts them — never start or restart them yourself**).

**Playwright notes**

- **Accept the certificate first**, or the app renders a blank page: navigate to
  `https://<api-host>/swagger/index.html`, click **Advanced** on the interstitial. Without this,
  `AbpUserConfiguration/GetAll` fails with `ERR_CERT_AUTHORITY_INVALID` and nothing bootstraps.
- **Type passwords with `slowly: true`.** A plain fill does not fire Angular's key handlers, the
  **Authorize** button stays `[disabled]`, and the click silently does nothing — it looks exactly like an
  authentication failure. Confirm the button lost `[disabled]` before clicking.
- **Click `mat-label`** to open an Angular Material select; clicking the combobox or
  `.mat-mdc-select-trigger` times out because the label intercepts pointer events.
- `LdapParameter.isADUser` must be `false` locally, or e-signature validation tries to reach AD and
  500s after a ~21 s timeout.
- **Server-side 500s from `[DontWrapResult]` services land in the `AbpAuditLogs` table**
  (`ExceptionMessage`, `Exception`), not the Serilog file. Query it:
  `SELECT TOP 3 ExecutionTime, MethodName, ExceptionMessage FROM AbpAuditLogs WHERE MethodName LIKE '%Xxx%' AND Exception IS NOT NULL ORDER BY Id DESC`
- Verify the **live badge**, not just the count after a reload — a reload masks pitfall 1. Check the
  browser console for `Received message DTO: {… messageCount: N}` and confirm N is the *new* count.

---

# Guardrails

**Never seed client-owned configuration.** Standing instruction from the user, not a preference:
the action and cycle are ours to deliver; **who receives the message — and whether anyone does — is
the client's decision.** A deployment script must never write `pl_ordercycle_action_recipient` or
`pl_order_action_extended`. See Phase 4 for the full boundary and the two traps. A recipient row in a
**dev** database for testing is fine with the user's approval; it never goes in the script.

**Stop and ask — never assume:**

- **Which role receives.** Never pick one silently. Offer the roles that can open the destination page,
  with member counts, and flag any with zero members as permanently silent. Then let the client choose.
- **Any database write outside a dev localdb.**
- **Starting or restarting servers.** The user does this. Ask, then wait.
- **Touching `pharma-mes/src`** (the stale fork) or the desktop app's messaging engine.

**Report honestly.** If a build fails, show the output. If a step was skipped, say so. Never describe a
notification as delivered without a recipient count to back it. If configuration is missing, say the
feature will write rows and notify nobody — that is the system's characteristic failure and it is
silent by default.

---

# Out of scope — flag, do not fix

- Retrofitting the four existing client-supplied `actionTakenBy` call sites (`SampleLoginAppService.cs:269`,
  `RecordSampleDetailsAppService.cs:379,396`, `OrderReceiptAppService.cs:734`,
  `IdentificationSlipAppService.cs:1269`) — correct, but its own change
- Adding a `created_by` column to `pl_material_roa_number`
- `CheckPermissionsUsers` (`UIPermissionsAppService.cs:51-68`) filtering neither `is_Unassigned` nor
  `profile_view_status`, so withdrawn role assignments still confer UI permissions
- `NotificationBackgroundService` being hard-disabled (`var isEnabled = false`)
- `module-form-button-mapping.csv` being stale (no Batch Creation or Material ROA rows; the DB's
  `pl_module_control` is authoritative)

**Known latent issue to surface:** `SaveBatchCreationMessageAsync` reads its unread count inside the
unit of work exactly as pitfall 1 describes. It works today only because Hangfire makes it the
outermost UoW — it will report stale counts if ever called from within another UoW.
