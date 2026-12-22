# Desktop (C:\Pharma\pharma-mes) conventions for the Claude SDLC

Read-only static analysis, 22/12/2026, branch `fix/develop/produtSetupParity`. Nothing built, run or queried. Counts are grep-based, so read them as approximate. Paths are relative to `pharma-mes/`.

Short names used below:
- `SVC` = PharmaPro.ServiceLayer/Services
- `REPO` = PharmaPro.ServiceLayer/Data Access/Repositories
- `DAL` = PharmaPro.DAL/Class Files
- `WPRepo` = REPO/WaterParameterRepository/WaterParameterRepository.cs

## 0. Exemplars
- **Primary: Water Cycle > Water Parameter Setup** (added 07/10/2026). Also Sampling Points and Sampling Types. Covers View, Presenter, Service (validation, permission), Repository, DAL, versioned SPs, migration, unit tests, e-signature inside the transaction, audit log.
- **Older MVP shape: Storage Condition.** Widespread style, but do not copy its defects (section 12).

## 1. Layout
- net8.0-windows throughout. Solution `PharmaSolution.sln`, 12 projects: PharmaPro (WinExe), PharmaPro.BLL, .DAL, .DomainLayer, .ServiceLayer, .ServiceLayer.Tests, AmnilQC.BLL/.Lib/.SharedControls, AmnilDevExpressUC, ImportExport, PharmaProDiagnostics, pharma-mes.UITests.
- PharmaPro.UIAutomation.Tests exists on disk but is not in the .sln.
- New-style screens: `PharmaPro/Views/[Feature]/{I}XxxView.cs` (+Designer, resx), `PharmaPro/Presenters/[Feature]/XxxPresenter.cs`, `SVC/XxxService/{IXxxService,XxxService,XxxMessages,XxxValidation,XxxExceptions,XxxInput}.cs`, `REPO/XxxRepository/`, `DAL/pl_table.cs` + `pl_tableRow.cs`.
- Legacy: hundreds of `frm*.cs` in the PharmaPro root, `User Controls`, `UC Edit Forms`, `IPQCForms`, `OOSForms`.
- About 92 presenter files against hundreds of forms: MVP is the target, not the majority.

## 2. Wiring and DI
- No DI container. The View constructor builds the graph by hand: `new XxxPresenter(this, new XxxService(new XxxRepository()))` (Views/WaterCycle/WaterParameterSetupView.cs:42, Views/StorageConditionAddEditView.cs:74). Consistent in MVP screens.
- The View exposes controls and events through `IXxxView`; button handlers only raise events. Views commonly expose raw Infragistics controls (`UltraTextEditor`, `UltraGrid`), so views are not UI-agnostic.
- Exemplar Service: validation, messages and permission checks, with an injectable `Func<long> profileId` for tests. Repository: transaction + e-signature. DAL class: ADO.NET calls.
- Older services are thin pass-throughs, with validation in the presenter (StorageConditionAddEditPresenter `Validate()`).

## 3. Data access
- Dominant: ADO.NET `PharmaDB.CreateCommand(name, true)` (DAL/PharmaDB.cs:221-240). About 721 generated `*Row.cs` table classes.
- Dapper is rare: `DAL/DapperAccess/PharmaDapperDB.cs`, about 5 consumers (security level forms, FrmStockReshuffle, ESignatureDapperService). It is not the norm, despite what the root CLAUDE.md suggests.
- Inline SQL is widespread legacy: about 1,000 text-command lines, about 315 concatenated `CreateCommand` lines, and about 646 files under PharmaPro calling CreateCommand directly. New code: SP only, parameterised.
- `PharmaDB()` swallows a connection failure, shows a MessageBox and leaves the connection null (PharmaDB.cs InitConnection).
- Server time: `sqlHelper.GetServerDate()` (SP `GetServerDate`, DAL/sqlHelper.cs:1243). About 123 `DateTime.Now` uses remain; do not add more.

## 4. Stored procedures
- Names are mixed: about 6,300 distinct names called. About 3,300 `pl_{table}_{Verb}`, about 260 `sp_*`/`Sp*`, about 2,800 bare PascalCase.
- Newest module rule: writes are `pl_{table}_{Verb}` (`pl_water_parameter_Insert`, `_SetStatus`); reads and checks are `sp_*` (`sp_GetAllWaterParameter`, `sp_WaterParameterAuditLog`, `sp_WaterParameterHasPermission`).
- Scripts: `PharmaPro.DAL/StoredProcedures/<ProcName>.sql`, one proc per file, `CREATE OR ALTER`, header comment with rule IDs. 51 files only; **the other thousands exist only in the database.** Read them with a SELECT on `sys.sql_modules`.
- Schema and data scripts: `PharmaPro.DAL/Migrations/YYYY-MM-DD_slug.sql`. Idempotent guards, `SET XACT_ABORT ON`, header with spec/plan paths, the procs to run after, and a rollback block. New tables are system-versioned (`_history`), with a `timestamp uniqueidentifier` concurrency column. Also registers `pl_module`, `pl_module_control` and profile grants (2026-10-07_water_parameter_setup.sql).
- Stray .sql files in the repo root are not a convention.
- Deployment: manual, no runner or CI found. Use `sqlcmd -f 65001` (UTF-8, from user memory, not from repo). `pharma-mes/CLAUDE.md` requires both UAT databases (10.72.88.5/Quest_CSV_UAT_QA and 10.72.88.4/Quest_CSV_UAT).

## 5. Transactions
- `using var objDb = new PharmaDB(); objDb.BeginTransaction(); try {...; CommitTransaction()} catch {RollbackTransaction(); throw;}` (WPRepo:47-76).
- One server date is used for both the row and its e-signature, because the audit log joins on (table_pid, table_name, action_date) (WPRepo:51-52; sp_WaterParameterAuditLog.sql header).
- SPs join the caller's transaction (`@@TRANCOUNT`), never roll back one they did not open, and `THROW 50001` with the exact user message (pl_water_parameter_Insert.sql). The repository maps 50001 to a validation exception.
- Old repositories often rethrow `new Exception(ex.Message)`, which loses type and stack.

## 6. Concurrency
- Rule: every editable form captures the row version at load and checks on save.
- Older: static `DAL/ConcurrencyHelper` (`GetTimestamp` via `sp_GetConcurrencyTimeStamp`, then `FormLoadTimeStamp`); used in about 78 files. It is global state shared by all open forms.
- Newer: the row carries the timestamp into `SetStatus(..., loadedTimestamp, Guid.NewGuid())`; 0 rows means conflict, so roll back and raise a concurrency exception, and the grid reloads (WPRepo:78-108; AddEdit presenter `SaveStatus`). Prefer this.
- Legacy message: "The record has already been updated by another user!".

## 7. E-signature and audit trail
- Order: validate, then e-signature dialog, then write. Cancelled signature saves nothing and the form stays open.
- `new ESignatureView { Action, TriggerFormName, TriggerButtonName = "Save" }.ShowDialog(owner)`, then check `PublicVariables.IsAuthorized` (WaterParameterAddEditPresenter.cs:199). About 139 `new ESignatureView(` sites. Action string looks like "Storage Condition Parameter - Created".
- It writes `PublicVariables.Remarks` and `ActionType`. Failed passwords go to `pl_esignature_error_logs`. Authentication is LDAP (XMLFiles/AD.config).
- Log inside the transaction: `ESignatureLog(objDb, pid, table, "Id", remarks, actionType, userId, date)` (WPRepo:59). About 72 such calls.
- The 6-argument overload (no objDb) opens its own connection, so it is not atomic (StorageConditionRepository.cs:218). About 10 such matches by my pattern. Do not use it.
- Audit log: current row UNION history table, joined to `pl_esignature_logs`; one snapshot per change with Action, Remarks, "Done By", "Date:Time"; optional date range; a separate `XxxAuditLogView`.
- CLAUDE.md treats a missing e-signature on a state-changing write as a Blocker.

## 8. Permissions
- `sqlHelper.ManageControlAccessibility(this, PublicVariables.ProfileID)` (sqlHelper.cs:4259), about 258 matches. It enables or disables controls by Form.Name = `pl_module.module_form_name` and control name = `pl_module_control.control_name`.
- Newest modules re-check in the Service before writing (`HasPermission`, WaterParameterService.cs:112,139,157; `sp_WaterParameterHasPermission`). Follow this.

## 9. Grids, controls, dialogs, strings
- **Infragistics is the standard UI**: about 824 `UltraGrid` designer declarations and 0 DevExpress `GridControl`. Editors are UltraCombo, UltraTextEditor, UltraCheckEditor. DevExpress 24.1 is for reports, rich edit and spreadsheet. CLAUDE.md has this backwards.
- Reusable: `Views/WaterCycle/Common/` (HouseGridStyle, MasterGridKit, HouseCombo, DualListPicker, input guards). `PublicMethods.InitalizeGridLayout` / `InitalizeComboLayout`.
- Forms open as MDI children; add/edit opens with `ShowDialog`.
- **Dialogs are `MessageBox.Show`** (about 14,000 lines). No `messageDialog` component exists (noted in Views/CalculationSetupModule/frmCSParameterMapping.cs:18). Caption from `GetMessageCaption()` (sqlHelper.cs:1354). Pass the owner form in new code.
- Common strings: "<Field>, <Field> is/are required!"; "<Name> already exists!"; "... has been created successfully." / "edited successfully."; "Error saving record!\n..."; "Error in loading data!..."; "Are you sure you want to discard the changes?".
- New modules: every string is a constant in `XxxMessages`, all validation errors are collected into one pop-up in form order, and Save is disabled while submitting.
- Dropdown values come from `pl_combo_value`; inactive-but-assigned values are handled.

## 10. Menu and screen tracing (steps for an explorer)
1. `PharmaPro/frmMain.designer.cs` `ultraExplorerBar`: item `Text` / `Key` / `Tag` (e.g. line 2043-2047). Not `pl_module` alone.
2. `PharmaPro/frmMain.cs`: `e.Item.Key == "..."` branch (about line 14911) gives the form class; a `case "FormName":` around line 10150 resets the field on close.
3. View .cs/.Designer: button handler raises an event; find the subscription in the Presenter (legacy forms: code is all in the handler, including CreateCommand).
4. Presenter to Service to Repository to `DAL/pl_xxx.cs`; grep `CreateCommand("` for proc names.
5. Proc body: `PharmaPro.DAL/StoredProcedures/`, else `sys.sql_modules`. Follow nested EXECs.
6. Writes: also check ESignatureLog, ConcurrencyHelper, ManageControlAccessibility, pl_action_taken / pl_action_message (workflow tasks).
7. Grep the table name in web `PharmaSolutionDbContext.cs`.

## 11. Reports, config, build, tests
- Reports: mostly RDLC + ReportViewer (about 3,600 .rdlc under `PharmaPro/OutputFiles/RDLC/{npl,quest,report}`, per client; about 64 .cs files reference the viewer). DevExpress XtraReports in about 26 files (`PharmaPro/Reports`). New RDLC must be registered in the csproj. See `COA_RDLC_REPORT_CREATION_STEPS.md`.
- Config: `XMLFiles/Pharma.config` (ServerName, DatabaseName, optional user/password; empty user means Integrated), read by PharmaDB.cs:126 and DapperConfig. Also AD.config, TimePeriod.config, etc. Source is `PharmaPro/OutputFiles/XMLFiles/` (tracked in git, so credentials risk). `appsettings.json` is secondary.
- Working tree has local uncommitted patches (Pharma.config, appsettings.json, DapperConfig, PharmaDB, ESignatureRepository, frmLogin, untracked DevLdapBypass.cs). Never stage them.
- Existing `CLAUDE-SECURITY-*` folders record serious findings (credentials in config, client-side-only authorisation).
- Build: `dotnet build PharmaSolution.sln` (assumed; `build_output.txt` shows NU1603/1902/1701 warnings). Needs DevExpress and Infragistics feeds/licences. No .github CI. Claude should not launch the app; the user does.
- Tests: `PharmaPro.ServiceLayer.Tests`, xUnit + Telerik JustMock (Moq also referenced), mocking `IXxxRepository` (WaterParameterTests.cs). Test names cite acceptance-criteria IDs. UI: `pharma-mes.UITests` (FlaUI 5, NUnit/MSTest). `PharmaPro.Integration.Tests` and `PharmaPro.UI.Tests` do not exist.

## 12. Legacy, do NOT copy
1. SQL or CreateCommand in forms, presenters or user controls.
2. Concatenated SQL (StorageConditionRepository.cs:52,72).
3. E-signature logged outside the transaction (StorageConditionRepository.cs:218).
4. `PublicVariables.IsAuthorized = true` to skip signing (User Controls/ucNonRelnView.cs:943; UC Edit Forms/frmNonRelnEdit.cs:2428 "Temporary fix").
5. `finally { CloseForm(); }` after a failed save (StorageConditionAddEditPresenter.Save).
6. Delete-and-reinsert of children recorded as "Create" (StorageCondition update).
7. Uniqueness check returning false on exception (`IsUniqueValue`).
8. `new Exception(ex.Message)` rethrow; `objDB` static/field reuse in sqlHelper.
9. Manual permission-free writes, `DateTime.Now`, hard-coded combo values.
10. Legacy `pl_water_*` tables (retired subsystem per the 2026-10-07 migration header).

## 13. Tables shared with the web app
- Same database. The web `PharmaSolutionDbContext.cs` has about 794 `ToTable("pl_...` mappings, including pl_user, pl_module, pl_module_control, pl_profile_module_control, pl_combo_value(_extended), pl_esignature_logs, pl_rack(_shelf), pl_storage_condition, pl_water_parameter (line 33148; used by OrderCycle WaterQcPlanningService.cs:41).
- Any desktop column or table change must be checked against the web entity. Business logic in desktop SPs is not reused by the web (web is EF only).

## 14. Where pharma-mes/CLAUDE.md is wrong
| Claim | Reality |
|---|---|
| ".NET Framework" | net8.0-windows |
| "DevExpress (Infragistics legacy in some)" | Infragistics is primary for UI; DevExpress mainly reports |
| "Notifications via messageDialog only... migration in progress" | No such component; MessageBox everywhere |
| Tests: Integration.Tests, UI.Tests | Do not exist; real: ServiceLayer.Tests, pharma-mes.UITests, UIAutomation.Tests (not in sln) |
| "DAL = pl_*Row.cs + repositories"; "DomainLayer = domain entities" | Repositories live in ServiceLayer/Data Access; table rows live in DAL |
| Solution list | Omits ImportExport, PharmaProDiagnostics |
| "../docs/desktop/modules, ../docs/DATABASE.md, MASTER-DOCUMENTATION-GUIDE.md, patterns/desktop-ui-conventions.md" | None exist at C:\Pharma\docs |
| "../api/CLAUDE.md", "desktop-app/" | Folders are pharma-mes-web, pharma-mes |
| "Every state-changing repository method calls into pl_esignature_logs" | A rule, not uniformly true; atomicity also varies |
| "Date captured via GETDATE()" | Via GetServerDate(); DateTime.Now also present |
| ultraExplorerBar is the truth | Correct file is frmMain.designer.cs; dispatch is by Item.Key in frmMain.cs; DB rows still drive permissions |

## 15. Suggested workflow rules for desktop work
1. Explore: trace per section 10; record the nearest exemplar with file:line.
2. Plan: list SP and migration files, pl_module/pl_module_control rows, message strings, e-signature actions, web-shared tables.
3. Build: Water Cycle shape; SP files versioned; never edit a DB-only proc without first scripting its current definition into StoredProcedures/.
4. Test: xUnit service tests; SQL verified on the DB; user launches the app for UI checks.
