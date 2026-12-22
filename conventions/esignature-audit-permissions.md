# E-signature, audit trail, permissions, segregation of duty

Read from the code on 2026-12-22. Line numbers drift; check before citing. This describes practice, not regulatory compliance.

Also read: [exploration](../rules/exploration.md), [database and deployment](../rules/database-and-deployment.md) (the e-signature log is append-only), [testing](../rules/testing.md).
**Web signed writes:** `pharma-mes-web/docs/auth/esignature-policy.md` is the house rule. Read it first. Screen permissions: `pharma-mes-web/docs/auth/production-service-permissions.md`.

`API/` = `pharma-mes-web/aspnet-core/src/`, `TEST/` = `pharma-mes-web/aspnet-core/test/PharmaSolution.Tests/`, `UI/` = `pharma-mes-web-ui/src/`, `DESK/` = `pharma-mes/`.

## All platforms

- Enforce on the server (web) or in the service layer (desktop). A disabled button or hidden menu is not a control.
- Write the data and its signature row in one transaction. Any failure after the first write must roll both back.
- Refuse before writing. Check every item of a batch before writing the first.
- Take the actor from the validated signer, else the session. Never from a client-sent or literal id.
- Plan the signed (form, button), its registration and its grants together. State them in the implementation plan.

## Web API

### Order of a signed write

1. `[AbpAuthorize]` on the service, then the button grant for the session user.
2. Record exists, state allows, payload valid. All before the credential.
3. `ValidateCredentialAsync(credential, form, button)` (`API/PharmaSolution.Shared/ESignature/ESignatureAppService.cs:353-386`). The button's configured level decides the factors.
4. Record lock and re-check if the state can move while the dialog is open (`API/PharmaSolution.OrderCycle/QcRelease/Services/QcReleaseService.Guards.cs:177-195`).
5. Write, flush, then `LogAsync` once per signed record, in the same unit of work (`ESignatureAppService.cs:409-433`).
6. Send notifications after the write; keep the signature inside the transaction.

- `LogAsync` does not save; the caller owns the unit of work. It writes `pl_esignature_logs` and truncates remarks to 255 and action type to 50.
- For several records or two signers use `ISignedWriter` (`API/PharmaSolution.ProductionCycle/BatchManufacturing/Domain/SignedWriter.cs:69-123`). It refuses a row id of 0 or less (`:182-194`).
- Keep (form, button) as constants (`SigningButtons.cs`, `OrderCycle/Constants/OrderCycleSigningButtons.cs`) and ship a registration seed with each new one. Unregistered buttons are refused.

### Permissions

- Default deny: the fallback policy requires sign-in (`API/PharmaSolution.Web.Host/Startup/Startup.cs:136`). Every app service declares `[AbpAuthorize]` or `[AbpAllowAnonymous]`.
- A screen permission is `pl_module.module_form_name`, registered at startup with every `PermissionNames` constant (`API/PharmaSolution.Core/Authorization/PharmaSolutionAuthorizationProvider.cs:45-69`). A new name needs its `pl_module` row, or nobody can be granted it.
- Buttons: `IButtonGrantChecker.EnsureGrantedAsync(module, form, control)`. It also holds the signer, co-signer and terminal operator to the same button (`API/PharmaSolution.Application/Authorization/Accounts/UIPermissions/ButtonGrantChecker.cs:95-180`).
- Follow the policy doc for dialog pages and desktop-called endpoints that have no button grant ("Open" section). Do not invent new exemptions.

### Actor, segregation of duty, refusals

- Two-person signatures write one row: `action_taken_by` plus `co_signer_id`. The same person is refused (`ESignature/Signing/CoSignerEligibility.cs:17`).
- "Not the person who did the earlier step": `SegregationOfDuty.EnsureDifferentPerson` with the spec's exact text (`API/PharmaSolution.Shared/Qhp/SegregationOfDuty.cs:18`).
- Where a record's actor, SoD check and signature must be one person, require signer = session user (`QcReleaseService.Guards.cs:306-316`).
- Throw refusals. Never return `Success=false` after a write.
- Failed password or PIN attempts count towards lockout in their own unit of work (`API/PharmaSolution.Core/Authorization/Users/CredentialAttemptGuard.cs`). No web failed-signature log table was found.
- A refusal found by re-check after signing is kept as a `[not applied: ...]` row in a `RequiresNew` unit of work (`API/PharmaSolution.Shared/Qhp/NotAppliedAuditWriter.cs:61-68`).

### Reading audit history

- Gate the read with the screen permission. Return action, remarks, done-by and time, newest first; validate the date range.
- EF exemplar: per-action snapshot table plus older signature-log rows (`API/PharmaSolution.ProductionCycle/Ipqc/Dcp/DcpAppService.cs:662-732`).
- Some tables are system-versioned; map them `IsTemporal` (`PharmaSolutionDbContext.cs:1655`). The calculation-setup audit log relies on a stored procedure: legacy, do not copy.

### Guard tests (run the relevant ones; extend them with new code)

- `TEST/ESignature/SignedButtonRegistrationTests.cs` (every signed button seeded, constants only)
- `TEST/Conventions/ApplicationServiceAuthorizationConventionTests.cs`, `ProductionServicePermissionConventionTests.cs`, `DirectSignatureWriteConventionTests.cs`
- `TEST/ESignature/FailedSaveLeavesNoSignatureTests.cs`, `TwoPersonSignatureTests.cs`; `TEST/Qhp/SegregationOfDutyTests.cs`, `*LockWiringTests.cs`

### Exemplars

- Signed CRUD: `DcpAppService.cs:235-317` with `SignedAsync` (`:776-801`).
- Validate before the unit of work, log inside it: `BatchManufacturing/Services/BatchManufacturingAppService.cs:507-560`.
- Guard order: `QcReleaseService.Guards.cs:27-35`. Copy the guards, **not** the catch blocks (below).

## Web UI

- Sign through `ButtonSecurityService.authorize({moduleName, buttonName, actionLabel, esignatureData})` (`UI/shared/services/button-security.service.ts:98-123`). `moduleName` is the form name. A failed level lookup signs nothing.
- Send `credentialFrom(auth)` in the business request (`UI/shared/utils/credential-from.util.ts:28-39`). The dialog writes no signature.
- Reason then signature (reject, revert): `UI/shared/services/reason-authorize.service.ts`; cancel at any step writes nothing.
- Exemplars: `UI/app/features/dcp/shared/dcp-esign.helper.ts`, `UI/app/features/batch-disposition/batch-disposition.component.ts`.
- Routes: `canActivate` with `AppRouteGuard` and `PermissionGuard` plus `data.permission`. `PermissionGuard` allows a route that names none (`UI/shared/guards/permission.guard.ts:26-29`).
- Buttons, by registration: `UIPermissionService.checkPermissionsForComponent` (`UI/shared/services/ui-permission.service.ts:143`); unregistered or errored means disabled. By role: `isGranted(PermissionNames.X)`. Follow the nearest module and name the choice in the plan.
- A 403 is already shown by `UI/app/core/interceptors/auth-error.interceptor.ts`; do not show a second dialog.

## Desktop

### Order of a signed write (exemplar: Water Parameter Setup)

1. Validate (`DESK/PharmaPro/Presenters/WaterCycle/WaterParameterAddEditPresenter.cs:122`).
2. Open `ESignatureView` with action and trigger form/button; continue only if `PublicVariables.IsAuthorized` (`:128`, `:199-211`). Cancel writes nothing.
3. Service re-checks permission and validation (`DESK/PharmaPro.ServiceLayer/Services/WaterParameterService/WaterParameterService.cs:109-148`).
4. Repository: begin transaction, write, `ESignatureLog(objDb, ...)`, commit; roll back on error (`DESK/PharmaPro.ServiceLayer/Data Access/Repositories/WaterParameterRepository/WaterParameterRepository.cs:47-104`). A concurrency conflict logs nothing.

- Use one server date for the row and its signature; the audit query joins on it (`DESK/PharmaPro.DAL/StoredProcedures/sp_WaterParameterAuditLog.sql`).
- Signer is the logged-in user (`PublicVariables.UserID`), checked against the directory; failed passwords go to `pl_esignature_error_logs` (`DESK/PharmaPro/Views/ESignatureView.cs:110-126`). That dialog takes one person only.
- Permissions: `sqlHelper.ManageControlAccessibility` sets control state (`DESK/PharmaPro.DAL/Class Files/sqlHelper.cs:4259`); **also** check in the Service (`sp_WaterParameterHasPermission`). Register `pl_module`, `pl_module_control` and profile grants in the migration.
- Audit view: current plus history rows joined to the signature, with an optional date range.
- Tests: `DESK/PharmaPro.ServiceLayer.Tests/WaterParameterTests.cs` (permission refusals at `:255`, `:302`). Also verify in the running app.

## Do not copy

These are in current code. Report them; do not extend or describe how to abuse them.

| Pattern | Where |
|---|---|
| `catch (Exception)` returns `Success=false` after writes, so data and signature can commit while the user sees failure | `QcReleaseService.Release.cs:274`, `QcReleaseService.Disposition.cs:152`, `QcReleaseService.Reject.cs:142`, `QcReleaseService.Revert.cs:138` |
| Signature rows written without a credential check, for desktop callers | the `Exempt` list in `TEST/Conventions/DirectSignatureWriteConventionTests.cs` |
| Legacy direct signature savers (`SaveEsignature`, `SaveRangeEsignatureAsync`) | `ESignatureAppService.cs:441-509` |
| Signature logged outside the transaction (overload without `PharmaDB`) | `DESK/.../StorageConditionRepository/StorageConditionRepository.cs:218` |
| `IsAuthorized = true` set without the e-signature dialog | `DESK/PharmaPro/User Controls/ucNonRelnView.cs:943`, `DESK/PharmaPro/UC Edit Forms/frmNonRelnEdit.cs:2428` |
| Opening `EsignatureComponent` directly, or mapping credential fields by hand | older UI screens |
| `DateTime.Now` for new signature or audit stamps (use `Clock.Now` on web, server date on desktop) | several web and desktop writes |

`pharma-mes-web/docs/swallowed-errors-after-writes.md` is a dated triage list: some entries are since fixed, so re-check each before relying on it.
