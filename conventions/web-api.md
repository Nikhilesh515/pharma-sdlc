# Web API conventions

Binding for new work in `pharma-mes-web/aspnet-core` (.NET 8, ABP, SQL Server).

- General rules: [exploration](../rules/exploration.md), [testing](../rules/testing.md), [database](../rules/database-and-deployment.md), [git](../rules/git-and-safety.md).
- Signing, audit and permission detail: [esignature-audit-permissions.md](esignature-audit-permissions.md).
- SQL scripts and shared tables: [shared-database.md](shared-database.md).

Paths: `S/` = `pharma-mes-web/aspnet-core/src/`, `T/` = `pharma-mes-web/aspnet-core/test/PharmaSolution.Tests/`. Line numbers drift; search by name if one misses.

## Where code goes

- Put entities in `PharmaSolution.Core/AppEntity/`, mappings in `PharmaSolution.EntityFrameworkCore`, features in `OrderCycle` or `ProductionCycle`. `S/PharmaSolution.Core/AppEntity/PlQcReleaseDisposition.cs:26`
- Put code both cycles need in `PharmaSolution.Shared`; ProductionCycle may reference OrderCycle, never the reverse. `S/PharmaSolution.Shared/Handoff/WorkflowHandoff.cs:35`
- Group by feature and follow the folder's existing layout (`Contracts/{Requests,Responses}` or `Dto`, `Services`, `Enums`). `S/PharmaSolution.OrderCycle/QcRelease/`
- Split a large service into partial classes by action. `S/PharmaSolution.OrderCycle/QcRelease/Services/QcReleaseService.Guards.cs:41`
- Do not write controllers; app services are exposed automatically. `S/PharmaSolution.Web.Core/PharmaSolutionWebCoreModule.cs:76`
- Do not change a ProductionCycle URL by accident; keep it with `[ServiceRouteName]`. `S/PharmaSolution.ProductionCycle/BatchManufacturing/Services/PreLCSteps/AreaUsersAppService.cs:24`, baseline `T/Conventions/ProductionCycleRoutes.txt`

## Entities and DbContext

- Name entities `PlXxx : EntityBaseWithLongIdPrimaryKey, IEntity<long>` and declare `Id` and audit columns yourself. `S/PharmaSolution.Core/AppEntity/PlQcReleaseDisposition.cs:26`
- Add both a `DbSet` and a fluent block. Without the `DbSet` the repository is null. `S/PharmaSolution.EntityFrameworkCore/EntityFrameworkCore/PharmaSolutionDbContext.cs:1222`, `:1247`, `:32558`
- Map every column with `HasColumnName`; use `pl_snake_case` for new tables and columns. Same file `:32562`
- Enforce one-per-scope rules with a unique index. Same file `:32565`
- Map system-versioned tables with `IsTemporal` and the exact history table name; declare triggers with `HasTrigger`. Same file `:2381`

## Data access and paging

- Use `IRepository<T,long>` and LINQ for every read and write. Port SQL logic to C#. `S/PharmaSolution.ProductionCycle/PMCycle/LotAvailabilityService.cs:21`
- Two exceptions only: `sp_getapplock` for locks, and Report Center reports run by stored procedure (`S/PharmaSolution.Web.Host/Reports/ReportDataService.cs:41`). Ask before anything else.
- Call `InsertAndGetIdAsync` (or save first) when you need the new id; it is 0 before save. `S/PharmaSolution.OrderCycle/QcProcessing/Services/QcReportNumberService.cs:115`
- Page in the database: filter, `CountAsync`, order, `Skip`/`Take`, return `PagedResultDto<T>`. `S/PharmaSolution.ProductionCycle/Ipqc/Dcp/DcpAppService.cs:113`
- Project to the DTO in the query; batch related reads instead of querying per row. Same file `:124`

## DTOs, mapping, validation, messages

- Map by hand (LINQ projection or object initialiser), as the nearest module does. `S/PharmaSolution.ProductionCycle/Ipqc/Dcp/DcpAppService.cs:127`
- Use the return shape of the nearest module: plain DTO / `PagedResultDto`, `ApiResponse<T>` (`S/PharmaSolution.Core/Dto/ApiResponse.cs:5`) or `ResponseDto<T>` (`S/PharmaSolution.Application/Extensions/Dtos/ResponseDto.cs:9`).
- In OrderCycle, ProductionCycle and Shared, declare each request reference property `?` or `[Required]`; a bare one is implicitly required. `T/Conventions/RequestDtoNullabilityConventionTests.cs:63`
- Validate in the service, in the order the spec lists, and throw `UserFriendlyException`. `S/PharmaSolution.ProductionCycle/Ipqc/Dcp/DcpAppService.cs:163`
- Pass 400, 403, 404 or 409 as the code to set the HTTP status; no code means 400. `S/PharmaSolution.Web.Core/ExceptionHandling/PharmaExceptionFilter.cs:24`
- Write messages as English literals, verbatim from the spec. Put texts used in more than one place in a `*Messages` class. `S/PharmaSolution.Shared/Qhp/QhpMessages.cs:10`
- Never return raw exception text; use `ClientErrorText.From(ex)`. `S/PharmaSolution.Core/Helper/ClientErrorText.cs:14`

## Authorization

- Put `[AbpAuthorize]` (or `[AbpAllowAnonymous]`) on every app service class. `T/Conventions/ApplicationServiceAuthorizationConventionTests.cs:47`
- Name permissions with `PermissionNames` constants. `S/PharmaSolution.ProductionCycle/Ipqc/Dcp/DcpAppService.cs:28`
- ProductionCycle: list on the class every screen that calls the service (any-of); narrow single-screen methods. `S/PharmaSolution.ProductionCycle/PMCycle/PMBatchCreationAppService.cs:29`, `:168`; see `pharma-mes-web/docs/auth/production-service-permissions.md`.
- QC Processing and QC Release use a bare class attribute with checks inside the method, before the `try`. Keep that when editing them. `S/PharmaSolution.OrderCycle/QcRelease/Services/QcReleaseService.cs:81`
- Take the actor from `AbpSession.UserId` and refuse if null; never from the request. `S/PharmaSolution.OrderCycle/QcRelease/Services/QcReleaseService.Guards.cs:53`
- Button grants and signatures: see [esignature-audit-permissions.md](esignature-audit-permissions.md).

## Transactions and concurrency

- Rely on ABP's unit of work per app-service method; do not open EF transactions.
- After any write, refuse by throwing. Returning a failure result commits the writes. `pharma-mes-web/docs/swallowed-errors-after-writes.md`
- Use `RequiresNew` only for a record that must survive the rollback. `S/PharmaSolution.Shared/Qhp/NotAppliedAuditWriter.cs:62`
- Lock rules spanning several rows with `IRecordLock.AcquireAsync`, all keys in one call. `S/PharmaSolution.Shared/Qhp/RecordLock.cs:62`
- In PM cycle code use its own keys (`pmstock:{id}`), taken in sorted order. `S/PharmaSolution.ProductionCycle/PMCycle/PmDispensingAppService.cs:824`
- After the signature and the lock, re-read the state; refuse with 409 and a "not applied" audit row. `S/PharmaSolution.OrderCycle/QcRelease/Services/QcReleaseService.Guards.cs:177`, `S/PharmaSolution.Shared/Qhp/RecheckRunner.cs:18`

## Write order, status, numbering

- Guard in this order: identity, permission, record eligible, state, type rules, payload, signature, lock and re-check, write, save, signature log. `S/PharmaSolution.OrderCycle/QcRelease/Services/QcReleaseService.Guards.cs:29`
- Give each action an explicit list of allowed statuses, re-read from the database, and name the current status in the refusal. Same file `:84`, `:155`
- Store status the way the table already does: enum as int, string constant, or `pl_combo_value` lookup. New tables: enum as int. `S/PharmaSolution.OrderCycle/QcRelease/Enums/QcReleaseEnums.cs:14`
- Mint numbers inside the committing transaction, never when a dialog opens. `S/PharmaSolution.OrderCycle/QcProcessing/Services/QcReportNumberService.cs:72`
- Use the configurable series (`PreviewConfigurationNumber` then `GenerateConfigurationNumberLogic`) for configured formats. Same file `:72`-`:85`
- For a fixed format, use a counter table under an applock. `S/PharmaSolution.OrderCycle/Slips/SlipNumberService.cs:34`
- Do not number with an unlocked `Max + 1`.

## Notifications

- Use the `action-recipient-wiring` agent; it analyses first and may conclude nothing should notify.
- Send through `IWorkflowHandoff.NotifyAsync`. `S/PharmaSolution.OrderCycle/ProductRoaNumberGeneration/ProductRoaNumberGenerationAppService.cs:442`
- Check `Notified` and `RecipientCount` and log a warning when nobody was told; delivery fails open. `S/PharmaSolution.Shared/Qhp/Notifications/IQcHoldNotifier.cs:59`
- Never assign recipients in code or scripts.

## Logging and time

- Log with `IAppLogger`, structured templates, prefixed `ServiceName - Method:`. `S/PharmaSolution.OrderCycle/QcRelease/Services/QcReleaseService.cs:95`
- Time is mixed (`DateTime.Now`, `Clock.Now`, `UtcNow`). Match what the same table or module already writes; do not mix within one column. `S/PharmaSolution.ProductionCycle/Ipqc/Dcp/DcpAppService.cs:243`, `:346`

## Tests

- Add tests under `T/` (xUnit, Shouldly, NSubstitute, EF InMemory); name them as sentences. `T/Qhp/QcReleaseRulesTests.cs:79`
- Add lock and guard wiring tests for new signed actions. `T/Qhp/QcReleaseLockWiringTests.cs:89`
- Keep `T/Conventions/` green; fix the code rather than widening a baseline.
- `dotnet test aspnet-core/PharmaSolution.sln` does not run `PharmaSolution.ProductionCycle.Tests` (not in the solution); run it by project.

## Exemplars

| For | Open |
|---|---|
| Guarded, signed state change with lock and re-check | `S/PharmaSolution.OrderCycle/QcRelease/Services/` (not its final `catch`) |
| Setup screen: paged list, ordered validation, signed writes | `S/PharmaSolution.ProductionCycle/Ipqc/Dcp/DcpAppService.cs` (not its `Max + 1` code) |
| Request and approval lifecycle, messages | `S/PharmaSolution.OrderCycle/QcProcessing/AdditionalSampling/`, `WorkAtRisk/`, `S/PharmaSolution.Shared/Qhp/` |
| Numbering | `QcReportNumberService.cs`, `SlipNumberService.cs` |
| Notification | `S/PharmaSolution.Shared/Qhp/Notifications/IQcHoldNotifier.cs` |
| SQL logic ported to C# | `S/PharmaSolution.ProductionCycle/PMCycle/LotAvailabilityService.cs` |

## Do not copy

| What | Where |
|---|---|
| `catch (Exception)` returning `Success = false` after writes | `S/PharmaSolution.OrderCycle/QcRelease/Services/QcReleaseService.Release.cs:274` |
| Stored procedures through `IStoredProcedureRepository` | `S/PharmaSolution.ProductionCycle/BatchCreation/BatchCreationAppService.cs:586` |
| Hand-built `SqlCommand` queries | `S/PharmaSolution.Web.Host/SignalRPendingTasks/Service/PendingTaskService.cs:73` |
| Raw `UPDATE`/`INSERT` and lock-hint SQL | `S/PharmaSolution.ProductionCycle/PurifiedWater/Domain/PurifiedWaterLocks.cs:37`-`:60` |
| Raw lock-hint reads | `S/PharmaSolution.ProductionCycle/Ipqc/DataEntry/IpqcEquipmentReservations.cs:68` |
| `EXEC` of a procedure from a repository (the shared number generator still does this; call the generator, do not imitate it) | `S/PharmaSolution.EntityFrameworkCore/EntityFrameworkCore/Repositories/HelperMethodRepository.cs:644` |
| Unlocked `Max + 1` numbering | `S/PharmaSolution.ProductionCycle/Ipqc/Dcp/DcpAppService.cs:888` |
