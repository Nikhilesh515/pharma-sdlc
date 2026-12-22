# Desktop conventions (pharma-mes)

Binding for new desktop work: WinForms, `net8.0-windows`, MVP + Repository + Service, stored procedures.
Process, testing, git and database rules: [`../rules/`](../rules/). See also [`esignature-audit-permissions.md`](esignature-audit-permissions.md) and [`shared-database.md`](shared-database.md).

Paths are from the workspace root. Short forms:

| Short | Path |
|---|---|
| `APP` | `pharma-mes/PharmaPro` |
| `SVC` | `pharma-mes/PharmaPro.ServiceLayer/Services/WaterParameterService` |
| `REPO` | `pharma-mes/PharmaPro.ServiceLayer/Data Access/Repositories/WaterParameterRepository` |
| `DAL` | `pharma-mes/PharmaPro.DAL` |

## Exemplar screens

- Copy **Water Parameter Setup** for master screens: `APP/Views/WaterCycle/WaterParameterSetupView.cs:28`.
- Sampling Points and Sampling Types follow the same shape: `APP/Views/WaterCycle/SamplingPointSetupView.cs:35`.
- For other screen types, find the nearest MVP module and check it against the "Do not copy" list.

## Where code goes

| What | Where (example) |
|---|---|
| View and its interface | `APP/Views/<Feature>/` (`APP/Views/WaterCycle/IWaterParameterSetupView.cs:10`) |
| Presenter | `APP/Presenters/<Feature>/` (`APP/Presenters/WaterCycle/WaterParameterSetupPresenter.cs:13`) |
| Service, input, messages, validation, exceptions | `.ServiceLayer/Services/<Name>Service/` (`SVC/WaterParameterService.cs:13`) |
| Repository and interface | `.ServiceLayer/Data Access/Repositories/<Name>Repository/` (`REPO/WaterParameterRepository.cs:10`) |
| Table class and row | `DAL/Class Files/pl_<table>.cs`, `pl_<table>Row.cs` (`DAL/Class Files/pl_water_parameter.cs:12`) |
| Procedures / migrations | `DAL/StoredProcedures/`, `DAL/Migrations/` |

- Do not add new `frm*.cs` screens in the `PharmaPro` root.

## Wiring

- There is no DI container. Build the graph in the View constructor (`APP/Views/WaterCycle/WaterParameterSetupView.cs:42`).
- Keep View handlers to raising events (`APP/Views/WaterCycle/WaterParameterSetupView.cs:51`).
- Presenter moves values and shows dialogs; rules live in the Service (`APP/Presenters/WaterCycle/WaterParameterAddEditPresenter.cs:122`).
- Make the Service testable: inject the repository interface and session values (`SVC/WaterParameterService.cs:40`).
- Check permission and validate again inside the Service write method (`SVC/WaterParameterService.cs:111`).
- Repository owns the connection and transaction (`REPO/WaterParameterRepository.cs:49`).
- DAL class takes a `PharmaDB`, so it joins the caller's transaction (`DAL/Class Files/pl_water_parameter.cs:18`).

## DAL and stored procedures

- New data access is a parameterised stored procedure (`DAL/Class Files/pl_water_parameter.cs:67`).
- Set type, size, precision and scale on parameters (`DAL/Class Files/pl_water_parameter.cs:72`).
- Use Dapper (`DAL/Class Files/DapperAccess/PharmaDapperDB.cs:13`) only where the module already does.
- Name writes `pl_<table>_<Verb>` (`DAL/StoredProcedures/pl_water_parameter_Insert.sql:6`).
- Name reads and checks `sp_<Name>` (`DAL/StoredProcedures/sp_WaterParameterHasPermission.sql:3`). Older names are mixed; do not rename them.
- One procedure per file, `CREATE OR ALTER`, header comment on top (`DAL/StoredProcedures/pl_water_parameter_Insert.sql:1`).
- Most procedures exist only in the database. Before altering one, script its current definition into `DAL/StoredProcedures/`.
- Name migrations `YYYY-MM-DD_slug.sql`, guard every statement, set `XACT_ABORT ON` (`DAL/Migrations/2026-10-07_water_parameter_setup.sql:21`).
- List the procedures to run and a rollback block in the migration (`DAL/Migrations/2026-10-07_water_parameter_setup.sql:12`).
- Make new audited tables system-versioned with a `timestamp` column (`DAL/Migrations/2026-10-07_water_parameter_setup.sql:42`).
- Deployment and shared tables: [`shared-database.md`](shared-database.md).

## Transactions

- Write the row and its e-signature in one transaction (`REPO/WaterParameterRepository.cs:53`).
- Take one server date and use it for both (`REPO/WaterParameterRepository.cs:52`).
- Roll back on every failure and rethrow with `throw;` (`REPO/WaterParameterRepository.cs:70`).
- A procedure joins the caller's transaction and never rolls back one it did not open (`DAL/StoredProcedures/pl_water_parameter_Insert.sql:23`).
- Raise business errors as `THROW 50001` with the exact user text (`DAL/StoredProcedures/pl_water_parameter_Insert.sql:41`), mapped in the repository (`REPO/WaterParameterRepository.cs:65`).
- Make next-code and duplicate checks atomic inside the insert procedure (`DAL/StoredProcedures/pl_water_parameter_Insert.sql:29`).
- E-signature, audit log and permission detail: [`esignature-audit-permissions.md`](esignature-audit-permissions.md).

## Concurrency

- Check the row version loaded with the row in the `UPDATE` itself (`DAL/StoredProcedures/pl_water_parameter_SetStatus.sql:24`).
- Return the affected count explicitly; `NOCOUNT ON` hides it from `ExecuteNonQuery` (`DAL/StoredProcedures/pl_water_parameter_SetStatus.sql:28`).
- Treat 0 rows as a conflict (`SVC/WaterParameterService.cs:145`) and reload the grid (`APP/Presenters/WaterCycle/WaterParameterAddEditPresenter.cs:182`).
- Do not use static `ConcurrencyHelper` in new screens; all forms share its state (`DAL/Class Files/ConcurrencyHelper.cs:10`).

## Grids and controls

- Use Infragistics for screens (`pharma-mes/PharmaPro/PharmaPro.csproj:6345`). DevExpress is for reports and document editors.
- Reuse `APP/Views/WaterCycle/Common/`: grid behaviour from `MasterGridKit` (`APP/Views/WaterCycle/WaterParameterSetupView.cs:35`).
- Apply the house grid look to grids built in code (`APP/Views/WaterCycle/Common/HouseGridStyle.cs:17`).
- Bind dropdowns with `HouseCombo` (`APP/Views/WaterCycle/Common/HouseCombo.cs:14`).
- Load dropdown values from `pl_combo_value`, keeping an assigned inactive value visible (`APP/Presenters/WaterCycle/WaterParameterAddEditPresenter.cs:45`).

## Dialogs and messages

- Use `MessageBox.Show`; no shared dialog component exists (`APP/Views/CalculationSetupModule/frmCSParameterMapping.cs:18`).
- Pass the owner form and the caption from the service (`APP/Presenters/WaterCycle/WaterParameterAddEditPresenter.cs:216`).
- Put every user string in `<Name>Messages`, verbatim from the spec (`SVC/WaterParameterMessages.cs:12`).
- Show all validation errors in one pop-up before the e-signature (`APP/Presenters/WaterCycle/WaterParameterAddEditPresenter.cs:122`).
- A cancelled signature saves nothing and leaves the form open (`APP/Presenters/WaterCycle/WaterParameterAddEditPresenter.cs:128`).
- Disable Save while submitting (`APP/Presenters/WaterCycle/WaterParameterAddEditPresenter.cs:95`).
- Confirm before discarding changes (`APP/Presenters/WaterCycle/WaterParameterAddEditPresenter.cs:34`).

## Menu and permissions

- Add the menu item to `ultraExplorerBar` with `Key`, `Tag`, `Text` (`APP/frmMain.designer.cs:2043`) and add it to its group (`APP/frmMain.designer.cs:2058`).
- Open it from the `Item.Key` branch as an MDI child (`APP/frmMain.cs:14911`) and clear the field on close (`APP/frmMain.cs:10152`).
- Register `pl_module`, `pl_module_control` and profile grants in the migration (`DAL/Migrations/2026-10-07_water_parameter_setup.sql:72`). The View name and button names must match them.
- Call `ManageControlAccessibility` in the View constructor (`APP/Views/WaterCycle/WaterParameterSetupView.cs:33`). This is UI only; the Service check is also required.

## Reports

- Follow the report technology of the neighbouring screens. Most use RDLC with ReportViewer (`APP/frmBatchLogSheet.cs:140`).
- RDLC files loaded by path live under `PharmaPro/OutputFiles/RDLC/<folder>/`; the folder varies by company setting. The build copies `OutputFiles` to the output (`pharma-mes/PharmaPro/PharmaPro.csproj:6447`).
- Match the existing csproj entry for a new report (`pharma-mes/PharmaPro/PharmaPro.csproj:307`).
- Some reports are DevExpress XtraReports (`APP/Reports/rptAPQRGraphs.cs:1`).

## Tests

- Unit-test the Service in `PharmaPro.ServiceLayer.Tests` with xUnit and JustMock over the repository interface (`pharma-mes/PharmaPro.ServiceLayer.Tests/WaterParameterTests.cs:23`).
- Put the acceptance-criteria ID on each test (`pharma-mes/PharmaPro.ServiceLayer.Tests/WaterParameterTests.cs:59`).
- UI automation lives in `pharma-mes.UITests` (FlaUI). The person launches the app; see [`../rules/testing.md`](../rules/testing.md).

## Trace a screen

1. Find the menu text in `APP/frmMain.designer.cs` and note its `Key`.
2. Find that `Key` in `APP/frmMain.cs` to get the form class.
3. View button handler, event, Presenter subscription. Legacy forms do everything in the handler.
4. Presenter, Service, Repository, DAL class; search for `CreateCommand(` to get procedure names.
5. Read the procedure in `DAL/StoredProcedures/`, else in `sys.sql_modules` (SELECT only). Follow nested `EXEC`s.
6. For writes, check the e-signature log, concurrency check, permission and workflow tables.
7. Search the web `DbContext` for each table ([`shared-database.md`](shared-database.md)).

## Do not copy

- SQL in forms, presenters or user controls; concatenated SQL (`.../StorageConditionRepository/StorageConditionRepository.cs:52`).
- Inline SQL even in the exemplar's `GetByName` (`DAL/Class Files/pl_water_parameter.cs:40`).
- E-signature logged outside the transaction (`.../StorageConditionRepository.cs:218`).
- `throw new Exception(ex.Message)` (`.../StorageConditionRepository.cs:131`).
- A check that returns `false` when it throws (`.../StorageConditionRepository.cs:321`).
- Closing the form in `finally` after a failed save (`APP/Presenters/StorageConditionAddEditPresenter.cs:305`).
- Setting `PublicVariables.IsAuthorized = true` to skip signing (`APP/User Controls/ucNonRelnView.cs:943`, `APP/UC Edit Forms/frmNonRelnEdit.cs:2428`).
- Client time (`DateTime.Now`) for stored dates; use `sqlHelper.GetServerDate()` (`DAL/Class Files/sqlHelper.cs:1243`).
- A `MessageBox` with no owner (`APP/Presenters/WaterCycle/WaterParameterSetupPresenter.cs:93`).

## Where `pharma-mes/CLAUDE.md` is wrong

Follow this file where they differ.

| It says | Actual |
|---|---|
| .NET Framework | `net8.0-windows` (`pharma-mes/PharmaPro/PharmaPro.csproj:3`) |
| DevExpress, some legacy Infragistics | Infragistics is the screen standard |
| Use `messageDialog`, never `MessageBox` | No `messageDialog` exists; use `MessageBox` |
| Has `PharmaPro.Integration.Tests` and `PharmaPro.UI.Tests` | Neither exists; see Tests above |
| Repositories are in the DAL | They are in `PharmaPro.ServiceLayer/Data Access/Repositories` |
| Read `../docs/...` module, database and pattern docs first | Those files do not exist; read the code |
| `../api/CLAUDE.md`, `desktop-app/` | The folders are `pharma-mes-web/` and `pharma-mes/` |
| Some presenters are in `PharmaPro/Presenter/` | The folder is `PharmaPro/Presenters/` |
| Every state-changing method logs an e-signature | Required for new work; not true of all existing code |
