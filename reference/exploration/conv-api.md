# Pharma MES Web API conventions (as-is, read from code)

Snapshot: branch `feat/printSlipFlowFixes/QcHoldPoint`, HEAD b2aad6b81, with 13 uncommitted modified files. Counts are regex counts over `aspnet-core/src` (obj/bin excluded) and are approximate. No builds, tests or DB queries were run.
Paths: `S/` = `C:\Pharma\pharma-mes-web\aspnet-core\src\`, `T/` = `...\aspnet-core\test\PharmaSolution.Tests\`, `R/` = `C:\Pharma\pharma-mes-web\`.

## 1. Layout: where new code goes
- .NET 8, ABP 9.4. Projects: Core (entities `AppEntity/`, 938 files; `Authorization/`), EntityFrameworkCore (DbContext, `Scripts/`), Application (platform: users, settings, notifications, calc setup), Shared (e-signature, QHP, handoff), OrderCycle (287 cs), ProductionCycle (752 cs), Web.Core, Web.Host, Migrator, ReportDesignerConsoleApp.
- References: ProductionCycle -> OrderCycle -> Shared/Application -> Core. ProductionCycle cannot be referenced by OrderCycle; cross-cycle code goes in Shared (`S/PharmaSolution.Shared/Handoff/WorkflowHandoff.cs:31-36`).
- Feature code: `<Cycle>/<Feature>/` with `Contracts/{Requests,Responses}` (newer OrderCycle) or `Dto`, plus `Services/`, `Enums/`. DTO folder naming is inconsistent: Dto 29, Contracts 13, Dtos 9, DTO 4, DTOs 1.
- App services are auto-exposed as controllers (`S/PharmaSolution.Web.Core/PharmaSolutionWebCoreModule.cs:56-93`), URL `/api/services/{OrderCycle|ProductionCycle|Shared|app}/{Service}/{Method}`. Only 6 hand controllers (report/device/home). ProductionCycle route names are pinned by `T/Conventions/ProductionCycleRoutes.txt`; rename via `[ServiceRouteName]` (9 uses).
- Each cycle has its own `PharmaSolutionAppServiceBase`.
- Style: block namespaces 1730 files vs file-scoped 501 (new QC code file-scoped, ~29 primary-constructor classes). C# `Nullable` enabled in OrderCycle/ProductionCycle/Shared, not Application.
- Large services are split as partial classes by action: `QcReleaseService.{Guards,Release,Reject,Revert,Disposition}.cs`.

## 2. Entities and EF
- `PlXxx : EntityBaseWithLongIdPrimaryKey, IEntity<long>` with own `Id` (base only supplies IsTransient: `S/PharmaSolution.Core/AppEntity/EntityBaseWithLongIdPrimaryKey.cs`). No ABP auditing/soft-delete base classes (0 hits for FullAudited/ISoftDelete in AppEntity); audit columns are explicit (`CreatedDate`, `ReleasedBy`...). Example `PlQcReleaseDisposition.cs`.
- Tables `pl_snake_case`, mapped by fluent `modelBuilder.Entity<T>` (~942 blocks) + `DbSet` (~944) in the single `PharmaSolutionDbContext.cs` (~32k+ lines). Column names: snake_case in new tables, PascalCase in some (pl_purified_water_*). Always `HasColumnName`. No DbSet = repository silently null (`PharmaSolutionDbContext.cs:1221`). Example mapping :32558.
- System-versioned tables: `IsTemporal` + exact history table name (47 `IsTemporal(t` sites, e.g. :1655). Tables with triggers declare `HasTrigger` (:2381, :7034).
- Concurrency columns: `byte[] RowVersion` on newer tables (few: 6 `IsRowVersion`), unique indexes for one-per-scope rules (:32565).

## 3. Data access
- `IRepository<T,long>` + LINQ is the norm (241 files, ~3300 hits). Extra helpers: `InsertAndGetIdAsync` when the id is needed (identity is 0 before save; see `QcReportNumberService.cs` comment).
- Paging: `CountAsync` then `OrderByDescending(Id).Skip(input.SkipCount).Take(input.MaxResultCount)`, `PagedResultDto<T>`, keyword `Contains` filters (`S/PharmaSolution.ProductionCycle/Ipqc/Dcp/DcpAppService.cs:113-144`). Only ~10 files use PagedResultDto, ~20 use Skip; most worklists return the whole list (`QcReleaseService.GetWorklistAsync` filters in memory). Dynamic sorting is essentially absent (2 files).
- `AsNoTracking` rare (5 files), `WhereIf` rare (3).
- LEGACY, do not copy: stored procedures / `IStoredProcedureRepository.CreateCommand` / `CommandType.Text|StoredProcedure` (~24 files reference SP infrastructure: BatchCreationAppService, DispensingLcAppService:4713/4735, CounterCheckAppService:2199, CalculationSetupAppService:109+, CSParameterMappingAppService:152, SampleLoginAppService:625, PMBatchCreationAppService:1238, NotificationService, PendingTaskService with raw SqlCommand x12+). No FromSqlRaw and no [DbFunction] anywhere.
- Approved exception: `sp_getapplock` via `ExecuteSqlRawAsync` (`Shared/Qhp/RecordLock.cs:71`, `ProductionCycle/PMCycle/PmAreaLock.cs:29`, `OrderCycle/Slips/SlipNumberService.cs:57`).
- Undocumented other raw SQL (not covered by the exception; do not copy without approval): UPDLOCK/HOLDLOCK statements incl. UPDATE and INSERT in `PurifiedWater/Domain/PurifiedWaterLocks.cs:37-60`; `Ipqc/DataEntry/IpqcEquipmentReservations.cs:68`; Report Center / Designer ADO.NET (`Application/Reports/AdminReportAppService.cs`, `Web.Host/Reports/*`), where reports execute stored procedures by design (`Web.Host/Reports/ReportDataService.cs:41`).

## 4. App services, DTOs, mapping, validation, messages
- Manual mapping by LINQ projection / object initialisers. AutoMapper is barely used (9 attribute uses, 18 CreateMap, 7 files with ObjectMapper).
- Three return styles coexist: plain DTO / `PagedResultDto` (ABP wraps), `ApiResponse<T>{Success,Data,Message,Errors}` (OrderCycle), `ResponseDto<T>` (ProductionCycle). Roughly 64 and 99 files. Pick the style of the nearest module.
- Validation is hand-written guard code in the service, throwing `Abp.UI.UserFriendlyException` (~1700 sites in 155 files). No ICustomValidate/FluentValidation. `[Required]` on request DTOs (70 files).
- Status codes: `new UserFriendlyException(400|403|404|409, msg)` keeps HTTP status; code 0 -> 400 (`Web.Core/ExceptionHandling/PharmaExceptionFilter.cs:26-31`). 205 literal 400, 30 literal 409, 88 `(int)HttpStatusCode.x`.
- Messages are hard-coded English literals; no `L()` localisation in AppServices (0). Shared texts go in `*Messages.cs` classes (5: `Shared/Qhp/QhpMessages.cs`, `BatchLockMessages.cs`, `AdditionalSamplingMessages.cs`, `WorkAtRiskMessages.cs`, ...). Spec wording is quoted verbatim.
- Caught exceptions returned to client must pass `ClientErrorText.From(ex)` (`Core/Helper/ClientErrorText.cs`).
- Implicit-required trap: in Nullable projects every request DTO reference property must be `?` or `[Required]` (`T/Conventions/RequestDtoNullabilityConventionTests.cs`, with baseline file).
- Actor is server-derived from `AbpSession.UserId`; refuse if null; never a client-supplied or literal id (`QcReleaseService.Guards.cs` RequireSessionUser).
- Guard order (exemplar header `QcReleaseService.Guards.cs`): identity, permission, record exists/eligible, state allows, type rules, payload validation (all before signature), e-sign, lock + re-check, write, SaveChanges, audit log.

## 5. Authorization
- Default deny: fallback policy requires authentication (`Web.Host/Startup/Startup.cs:134-141`). Every app service must carry `[AbpAuthorize]` or `[AbpAllowAnonymous]` on the class (`T/Conventions/ApplicationServiceAuthorizationConventionTests.cs`).
- Permission = `pl_module.module_form_name`, registered at startup from DB plus every `PermissionNames` constant (131) (`Core/Authorization/PharmaSolutionAuthorizationProvider.cs`). Attribute form dominates: 195 `[AbpAuthorize(PermissionNames.x)]`, 19 literal strings, ~19 `IsGrantedAsync` in-body.
- ProductionCycle rule: class attribute lists every screen that calls the service (any-of), method attribute narrows (`R/docs/auth/production-service-permissions.md`; `T/Conventions/ProductionServicePermissionConventionTests.cs`).
- QC services use a bare `[AbpAuthorize]` + in-method check, outside try (`QcReleaseService.cs:30-57`).
- Button grants: `IButtonGrantChecker.EnsureGrantedAsync(module, form, button)` before a signed write (`Application/Authorization/Accounts/UIPermissions/ButtonGrantChecker.cs`).
- New pages/buttons are seeded by SQL (`Scripts/2026-12-21_Qhp_Seed_ModulesAndButtons.sql`): no grants in the script; never `Pages.*` names from seed rows.
- Floor terminals: `DeviceSessionServiceFilter` (`Startup.cs:114`), signer must be on area roster.

## 6. Transactions and concurrency
- One ABP ambient unit of work per app-service method; `[UnitOfWork]` explicit in 41 files (156 uses); `UnitOfWorkManager.Begin()` joins the outer one; `RequiresNew` only for records that must survive rollback (`NotAppliedAuditWriter.cs`, `WorkflowAppService.cs:511,645`). No manual EF transactions.
- After a write, a refusal must THROW. Returning `Success=false` commits the writes (`R/docs/swallowed-errors-after-writes.md`).
- Locks: `IRecordLock.AcquireAsync(RecordLock.KeyOf(table,id))` (sorted keys, 10 s, "Another user is saving the same record. Please try again.") then `IRecheckRunner.EnforceAsync` after e-signature -> 409 + "[not applied: ...]" audit row (`Shared/Qhp/RecordLock.cs`, `RecheckRunner.cs`; use in `QcReleaseService.Guards.cs` LockAndRecheckAsync). PM cycle equivalent: `PmAreaLock` / `AcquireAppLockAsync` (`PmDispensingAppService.cs:889`; keys like `pmstock:{id}`). Two helpers exist for the same mechanism; newest is RecordLock.

## 7. E-signature and audit trail
- Policy: `R/docs/auth/esignature-policy.md` (read before any signed write). Request DTO carries `AuthorizeDto? ESignature`; `ValidateCredentialAsync(credential, moduleFormName, buttonName)` BEFORE first write; after flush `LogAsync(table, id, refColumn, actionType, remarks, signer)` once, same UoW (`Shared/ESignature/ESignatureAppService.cs:409-433` -> `pl_esignature_logs`, remarks clamped 255). `ISignedWriter` (`ProductionCycle/BatchManufacturing/Domain/SignedWriter.cs`) for multi-record/two-person.
- (form, button) pairs are constants (`OrderCycle/Constants/OrderCycleSigningButtons.cs`, `BatchManufacturing/Domain/SigningButtons.cs`) and must be seeded; `SignedButtonRegistrationTests` fails otherwise. Segregation of duty server-side (`Shared/Qhp/SegregationOfDuty.cs`).
- `ESignatureAppService.CreateSignature` (dialog) writes nothing.
- Other audit: SQL temporal tables; domain log tables (`pl_bactch_activity_log` [sic] via `Shared/Qhp/ActivityLog/IQcHoldActivityLogger.cs`; `pl_*_log`); ABP audit log with `[DisableAuditing]` on secrets.

## 8. Status and numbering
- Status: C# enums stored as int on new QC tables (`QcReleaseStatus`, `PlQcReleaseDisposition.Status`), string constants on others (`DcpAppService` "Active - Not Verified"; `PlAdditionalSampling.Status`), and DB lookup tables/`pl_combo_value` names resolved at runtime (`PmDispensingAppService.cs:905-911`; `pl_*_status`). No single convention.
- Transitions: explicit allowed-from list per action, re-resolved from DB, message naming the current status (`QcReleaseService.Guards.cs`).
- Numbers: configurable series via `IConfigurationSetupAppService.PreviewConfigurationNumber` + `GenerateConfigurationNumberLogic`, minted inside the committing transaction, never on dialog open (`QcProcessing/Services/QcReportNumberService.cs`); fixed formats via counter table + applock (`Slips/SlipNumberService.cs`, SLIP-YY-nnnn).

## 9. Notifications / action recipients
- Read `C:\Pharma\.claude\agents\action-recipient-wiring.md` (two-call, analysis first). Notify only when a button completes a `pl_ordercycle_action` node; recipients configured on the destination node; only `profile_id` works; delivery fails open (check RecipientCount); config table `pl_ordercycle_action_recipient` is client-owned (do not script it).
- Code: `Shared/Handoff/WorkflowHandoff.cs:37` `IWorkflowHandoff.NotifyAsync` (preferred, newer); engine `EntityFrameworkCore/Helper/Messaging/MessageHelper.cs`; thin wrapper exemplar `Shared/Qhp/Notifications/IQcHoldNotifier.cs`. SignalR via `Web.Host/Hubs`, `SignalRPendingTasks` (legacy raw SQL). Hangfire for batch-creation messaging and jobs.

## 10. Logging, time
- `IAppLogger` (Serilog-style structured templates) in `Core/Interfaces`: ~155 files; `ILogger<>` 5; ABP `Logger.` 25. Use IAppLogger; prefix "ServiceName - Method:". Both Serilog and Log4Net are configured (`Startup.cs:225-231,279`).
- Time: `DateTime.Now` 381 hits, `Clock.Now` 84, `DateTime.UtcNow` 36. Local server time is effective; Clock.Provider not set. Mixed even within QC code.

## 11. Reports
- DevExpress 24.1 Report Center/Designer in `Web.Host/Reports` + `Application/Reports`, stored definitions in `AdminReport` table, data from stored procedures. Report-related SQL in `aspnet-core/migrations/*.sql` and `Scripts/Procedures`. This is the one area where SPs are the working mechanism; the rule docs do not mention it.

## 12. DB changes and deployment
- Hand-written idempotent SQL in `S/PharmaSolution.EntityFrameworkCore/Scripts/YYYY-MM-DD_Thing.sql` (145 .sql under Scripts, 95 dated at top level, ~94 files contain an existence guard or CREATE OR ALTER). Newer scripts: header comment stating purpose, `SET QUOTED_IDENTIFIER ON; XACT_ABORT ON`, `:on error exit`, apply `sqlcmd -b -I -f 65001 -i`. Prefixes: `_Schema_`, `_Seed_`, `_Register_`.
- Apply to BOTH UAT DBs (.5 Quest_CSV_UAT_QA, .4 Quest_CSV_UAT) and verify by query; local dev DB `Quest_Updated_Backup` is SELECT-only by default. EF reads every mapped column, so script before API deploy (`R/CLAUDE.md`). Reference data (combo values + extended row, settings, modules) counts as schema.
- Other script locations (legacy/inconsistent): `EntityFrameworkCore/DbScripts`, `Migrator/sql`, `aspnet-core/migrations`, EF `Migrations/` (last 20260708195512; do not add).
- Deploy: skill `C:\Pharma\.claude\skills\build-release\SKILL.md` builds from committed code into `C:\Pharma\builds\<date>`; order DB scripts -> stop pool -> API -> start -> UI. Secrets via env vars (`R/docs/auth/deployment-secrets.md`).

## 13. Tests and build
- xUnit + NSubstitute + Shouldly + EF InMemory (`T/`, plus `test/PharmaSolution.ProductionCycle.Tests`). ~4200 [Fact]/[Theory] attributes. Only `PharmaSolution.Tests` is in `PharmaSolution.sln`; ProductionCycle.Tests is not listed; `Web.Tests` references a nonexistent `Web.Mvc` project (`Web.Tests.csproj:14`).
- Convention tests (`T/Conventions/`): class authorization, permission map, DTO nullability, route inventory, signed button registration, config registry, direct signature writes, procedure manifest, lock wiring (`T/Qhp/*LockWiringTests.cs`).
- Service tests use fixture seeding real entities (`T/Qhp/QcReleaseRulesTests.cs`, `RdServiceFixture`); sentence-style names `A_product_that_does_not_comply_cannot_be_released...`. New ctor params are appended last / optional to keep fixtures working (seen in QcReleaseService ctor).
- Build: `dotnet build aspnet-core/PharmaSolution.sln`; tests `dotnet test` (not run here). No CI config found (.github absent).
- Plans/specs precedent: `R/docs/superpowers/{specs,plans}/YYYY-MM-DD-topic[-design].md`.

## 14. Git
- 5437 commits; two active authors. Branches: `<type>/<source-or-area>/<topic>` (`feat/develop/qc-processing`, `fix/develop/offlineDataEntryFixes`, `merge/<branch>`), base `develop`; origin/HEAD -> master.
- Commit subjects mixed: of last 600, 326 conventional `type(scope):`, 231 plain sentences, 43 merges. Style varies by author.
- Commit/push only when asked; never switch branches.

## 15. Exemplar modules
| Concern | Exemplar |
|---|---|
| Signed, guarded state transition; lock + recheck; partial classes | `OrderCycle/QcRelease/` (but see contradiction 1) |
| CRUD, paging, ordered validation, server signing | `ProductionCycle/Ipqc/Dcp/DcpAppService.cs` |
| Newest full feature (request/approve/reject, attachments, lifecycle, messages) | QC Hold Point: `OrderCycle/QcProcessing/{AdditionalSampling,WorkAtRisk}`, `Shared/Qhp/` |
| Number generation | `QcReportNumberService.cs`, `SlipNumberService.cs` |
| Notification | `IQcHoldNotifier.cs` + `WorkflowHandoff.cs` |
| Logic ported from SQL to C# | `ProductionCycle/PMCycle/LotAvailabilityService.cs` |

## 16. Contradictions / traps (docs vs code)
1. `QcReleaseService.ConfirmReleaseAsync` is cited as best exemplar, yet its `catch (Exception)` still returns `Success=false` after SaveChanges and the audit write (end of `QcReleaseService.Release.cs`), so writes commit while the user sees failure (finding #3 in `docs/swallowed-errors-after-writes.md`). Copy the guards, not the catch.
2. `R/CLAUDE.md` is mostly Angular UI guidance (old tree, refers to `ui/`, `desktop-app/`); it has no API architecture rules beyond the DB section.
3. Root CLAUDE.md "never raw SQL / only sp_getapplock" vs existing UPDLOCK data writes, Report Center SPs/ADO.NET, ~24 legacy SP files.
4. Root CLAUDE.md "schema ships as scripts, not EF migrations" vs EF migrations dated up to 2026-07 and four script locations.
5. QcRelease header says permission attributes cause 500 and must be checked in-method; ~214 methods/classes use permission attributes and a convention doc mandates them. Treat the header as stale/QC-specific (not verified at runtime).
6. `action-recipient-wiring.md` pitfall 5 says hand-insert `PlEsignatureLog` / CreateSignature only; e-signature policy requires `ValidateCredentialAsync` + `LogAsync`. Policy is newer.
7. Root CLAUDE.md local DB (.\SQLEXPRESS) vs repo CLAUDE.md two UAT servers: both apply (local analysis vs deploy), not stated anywhere together.
8. Uncommitted edits exist to tracked `appsettings.json` / `appsettings.Development.json` (local patches); never commit them. `AreaTransferAppService.cs` is deleted in the working tree (someone's work in progress).
