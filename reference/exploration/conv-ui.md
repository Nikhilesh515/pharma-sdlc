# Pharma MES UI (pharma-mes-web-ui): conventions from code

Surveyed read-only on branch feat/printSlipFlowFixes/QcHoldPoint (dirty tree). Paths relative to pharma-mes-web-ui/src unless stated. Counts are grep file counts (specs and generated proxies excluded where possible); treat as approximate.

"Follow" = newest and clearly intended. Best overall exemplars: `app/features/batch-disposition/` (dialogs, reason + e-sign, hand-written service, specs) and `app/features/qc-processing/additional-sampling/` (list + filtered table + gated buttons).

## 1. Layout and naming
- Feature folders `app/features/<area>/<screen>/` (21 top-level areas). Component, service, types and specs are co-located (batch-disposition/). Shared cross-app: `shared/` (services, utils, components, constants); feature-shared widgets: `app/shared/components/` (table-with-filters, table-filter-row, equipment-rail, pdf dialogs). Legacy ABP admin: app/{users,roles,tenants}.
- kebab-case `x.component.ts`, `x.service.ts`, `x.util.ts`, `x.spec.ts`. NOT consistent: folders with spaces/caps ("Pre LC Steps", "Initial Login", "Counter Check", "Offline Data Entry", "Select Stock"; 11 dirs). Do not add more.
- Path aliases: @app, @shared, @features, @env (tsconfig.json:11-18).

## 2. Routing and menu
- One routing file `app/app-routing.module.ts` (NgModule, forChild). ~100 loadComponent vs 5 loadChildren (admin only). Pattern: lines 876-886.
- New route: RouteNames + PermissionNames + getRouteByPermission in `shared/constants/route-names.constants.ts` (89, 244, 525); route with `data.permission` and `canActivate:[AppRouteGuard, PermissionGuard]`; `new MenuItem` in `shared/services/menu-route.service.ts` (567-570; 99 MenuItems). The sidebar renders that tree and AppRouteGuard admits only its routes (`inSidebar=false` for hidden ones, shared/layout/menu-item.ts).
- Consistency is partial: 103 component routes, 46 use PermissionGuard; about 60 leaf routes carry no data.permission of their own (some inherit). Permission in routing is often a string literal (app-routing:884) rather than PermissionNames.
- Unsaved-changes guards: 4 canDeactivate (app-routing 283, 359, 500, 544).

## 3. Components
- Standalone: 238 `standalone: true`, 45 `standalone: false` (incl. EsignatureComponent, app/esignature/esignature.component.ts:28).
- Extend `AppComponentBase` (shared/app-component-base.ts: l(), isGranted(), messageDialog, appSession): 78 classes only. `PagedListingComponentBase`: 3 users (legacy admin). CLAUDE.md overstates both.
- DI: constructor injection dominant; `inject()` in 52 files. `@Input` 42 files vs `input()` 2.
- Change detection: OnPush 58 files; manual markForCheck/detectChanges very common (~1160 calls). New screens call cdr.markForCheck()/detectChanges() after every async assignment (batch-disposition.component.ts).
- Templates mixed: *ngIf 139 files / @if 99; *ngFor 104 / @for 95.

## 4. State
- No store library. Plain component fields; BehaviorSubject in services (14 files); signals only 7 files; computed 2.
- Subscriptions: takeUntil in 42 files, takeUntilDestroyed in 8. 
- Draft autosave: `shared/services/draft/` (IndexedDB), used by about 45 components, with `app-draft-restore-banner` and shared/guards/unsaved-draft.guard.ts.

## 5. API access
- Real practice: hand-written `@Injectable({providedIn:'root'})` service per feature using HttpClient, URL `${environment.apiBaseUrl}/api/services/<Module>/<Controller>/<Action>`, typed interfaces, `.pipe(map(r => r.result))`. environment.apiBaseUrl appears in 152 files. Exemplar: `app/features/batch-disposition/work-at-risk.service.ts`, `app/features/dcp/shared/dcp-api.service.ts`.
- NSwag proxies (`shared/service-proxies/service-proxies.ts`, 153k lines, 81 proxy classes) are used by few screens (mostly users/roles/tenants); plus 4 side files (dcp-, ipqa-register-, ipqc-*-service-proxies.ts). Register in service-proxy.module.ts.
- Regenerate: `npm run nswag` (nswag/service.config.nswag; reads https://localhost:44311/swagger/v1/swagger.json, writes service-proxies.ts) with the API running. Git shows small manual add/remove edits (7cd346d1, 1043696f, 5a3b81ff), so a full regen would produce a large diff. Do not regen casually.
- Components injecting HttpClient directly: ~71 files. Legacy, do not copy.
- Interceptors: AbpHttpInterceptor, FloorOperatorInterceptor, AuthErrorInterceptor (service-proxy.module.ts:23-25), ServerUnreachableInterceptor (root.module.ts:62), loadingInterceptor (app/app.module.ts:90).

## 6. Forms and validation
- Mixed: Reactive (FormBuilder/FormGroup 33 files, markAllAsTouched 14) vs template-driven plain fields with ngModel (newer dialogs).
- Newer dialogs: button stays ENABLED, on click validate and mark missing fields red (QHP-GEN-004): `shared/helpers/required-fields.ts` validateRequired + global `.field-error` (6 users). Reactive forms keep markAllAsTouched/mat-error.
- Action buttons that are state-gated are disabled with a tooltip on a wrapper span explaining why (additional-sampling.component.html:50-65).
- Fields: `mat-form-field appearance="outline"` only (rulebook 5.1). Native <select> remains in 3 html files.
- Double submit: `shared/utils/single-flight.ts` (8 users). Dirty dialog close: `shared/utils/dialog-discard-guard.ts` guardDialogClose (6 users). Data-entry dialogs open with disableClose:true.
- Length constant MAX_REASON_LENGTH (shared/constants/reason.constants).

## 7. Tables, paging, search
- Angular Material mat-table (134 files; 160 files have <table).
- Every data table has a column filter row (rulebook 7): `[appColumnFilter]` directive (app/shared/components/table-filter-row/column-filter.directive.ts:51; ~89 files) for hand-built tables, or `app-table-with-filters` with TableColumn[] (~32 files).
- Mostly client-side lists. mat-paginator ~26 files; server paging with skipCount/maxResultCount in about 10. Default page size 10. Unpaginated tables capped at 8 rows with sticky header (360px).
- Exemplar: list = additional-sampling; paged = app/features/dcp/dcp-list (PageEvent, loading flag, finalize + detectChanges, dcp-list.component.ts:102-121).
- Column filter on a server-paged table filters loaded rows only; say so.

## 8. Dialogs and messages
- Only `MessageDialogService` (shared/components/message-dialog/): info, success, warning, error, confirm, all return Observable<boolean>. 158 files, ~1570 calls. error/warning/confirm are disableClose (confirm via WARNING type, Yes/No).
- Act after the user closes success: `messageDialog.success(msg).subscribe(() => refresh())` (batch-disposition.component.ts ~150). Subscribe even when nothing follows.
- There is NO `warn()` method (0 uses; `warning()` 101). CLAUDE.md is wrong.
- Feature dialogs: MatDialog.open (82 files) with width, maxWidth '95vw', autoFocus:false, disableClose:true, data; result via afterClosed + filter.
- Legacy still present, do not copy: abp.notify/abp.message 13 files, this.notify/this.message 9, alert()/confirm() hits in ~14 files (some are false positives), BsModalService in account AND users/roles/tenants.
- Error text: ABP shape is `err.error.error.message`. Use `serverErrorMessage(err, fallback)` (shared/utils/server-message.util.ts, 11 users) and `resultFailure(res)` for 200 {success:false}. Variants in code: `error.error?.message` (87+) etc., which misses the ABP message. 403 is already shown by AuthErrorInterceptor; check `isForbiddenHandled(err)` to avoid a second dialog (auth-error.interceptor.ts, forbidden-handled.helper.ts). 401 ends session there.

## 9. E-signature
- Never open EsignatureComponent by hand in new code. Call `ButtonSecurityService.authorize({moduleName (form name), buttonName, actionLabel, esignatureData:{tablePid,tableName,tableReferenceColumn}})` (shared/services/button-security.service.ts). It reads the security level (Normal / Toggle / 2 PIN) and opens the right dialog, one at a time. ~78 files call .authorize; ~8 still open(EsignatureComponent) directly.
- On authorized: send `credentialFrom(auth)` in the business request (shared/utils/credential-from.util.ts; 82 users); the server validates and logs the signature. The dialog writes no audit log.
- Multipart: `appendSignature(form, cred)` (signature-form.util.ts). Remarks: signatureRemarks / signerReason.
- Reject / revert / return: `ReasonAuthorizeService.run` (reason dialog, optional confirm, then e-sign; cancel at any step writes nothing) (shared/services/reason-authorize.service.ts, 8 users).
- Exemplars: batch-disposition.component.ts approve()/reject(); app/features/dcp/shared/dcp-esign.helper.ts.

## 10. Permissions on buttons (two mechanisms)
- A) DB button registration: `UIPermissionService.checkPermissionsForComponent(this, module, form, [{controlName:'btnCreate', ..., propertyName}])` (shared/services/ui-permission.service.ts:143; ~53 files; example create-batch-page.component.ts:570). Unregistered button stays disabled.
- B) Role permission: `isGranted(PermissionNames.X)` (~9 files, newest: batch-disposition canInitiate, decisionTooltip).
- Server re-checks every write. Hidden vs disabled: newer screens disable with a reason tooltip; rulebook 4.2 says never hide because disabled.
- Which one to use for a new screen must be decided per module (match neighbour).

## 11. Dates and numbers
- `DateFormatService.formatDate/Time/DateOnly` (shared/services/date-format.service.ts) using the site's Pharma Setting "Date Format"/"Time Format", default dd/MM/yyyy HH:mm:ss. It uses Angular formatDate with browser local time. There is NO moment import anywhere in app/shared, despite CLAUDE.md ("moment-timezone, UTC+5:45").
- Inconsistent: DateFormatService 27 files; toLocale*String 29 files; `| date:` with 5 different literal formats (YYYY-MM-dd is a week-year bug risk, 2 uses).
- Rulebook: dd/MM/yyyy; empty server dates blank, never 31/12/0001; never raw ISO.
- `shared/utils/date-time-local.util.ts` for datetime-local inputs. Pipes: decimal-places, dynamic-date-time-format, observation-value (shared/pipes).

## 12. Loading and errors
- Global wait cursor via loadingInterceptor + LoadingCursorService (counter). Local `loading`/`isLoading` flags (~60 files) with `finalize()`. No global spinner library. mat-spinner/progress-bar in ~23 files.
- Every subscribe should have an error handler that shows messageDialog.error (private fail() helper pattern, batch-disposition.component.ts end).

## 13. Styling
- Binding: `docs/patterns/ui-rulebook.md` (owner-approved 2026-10-12, later rulings through 10-29) + `ui-test-checklist.md`. ui-design-system.md is partly superseded (40px fields, Roboto).
- Tokens in `:root` of assets/style.css (~2436-2460); no raw numbers. Buttons 32px (36 inline with fields), fields 36px, table rows 36px, gaps 4/8/16, Source Sans 3, `--quest-blue`, light only, no white wrapper boxes, no icons in text buttons, button order secondary/destructive/highlight/primary-right, variants primary/warn/accent/stroked. Pre-LC Steps 38px exception.
- Verify at 1366x650 and 768x1024 touch. Restyle never changes behaviour.
- Component SCSS (scss ~160 files, css 25). Debt: style.css 4400+ lines with ~650 !important and repeated :root/token blocks; ::ng-deep in ~100 files. Do not add more.

## 14. Tests and lint
- Karma + Jasmine: ~196 spec files beside code; no fdescribe/fit. `npm test`, `npm run test:one` (headless; src/tsconfig.spec.single.json). New features ship component + service specs (batch-disposition, additional-sampling).
- Playwright: `playwright.config.ts`, `e2e/*.spec.ts` (old, few; `playwright:*` scripts). Protractor deprecated. `test2/` holds ad-hoc material.
- TSLint (`npm run lint`, tslint.json, max line 140; code often exceeds). .editorconfig: utf-8, spaces, final newline. No Prettier.

## 15. Never commit / local config
- Tracked but locally modified right now: src/assets/appconfig.json (local URLs), src/assets/appconfig.production.json and src/environments/environment.prod.ts (deployment hosts), tsconfig.tsbuildinfo (churn). .gitignore also has an uncommitted edit (adds .claude/, graphify-out/).
- appconfig.container.json is swapped in by Dockerfile; environment.ts/hmr.ts tracked.
- .claude/ files are tracked (incl. settings.local.json, test-config.json; not opened, check for secrets). dist, bin, obj, node_modules, *.png, test-results, playwright-report, e2e/.auth ignored. CLAUDE-SECURITY-*/ scan folders sit in repo root.

## 16. Commit style
- About 60% of recent non-merge subjects use Conventional Commits (`feat(scope):`, `fix(scope):`; 178 of 300); newest ones are plain sentence-case descriptions ("Add the Batch Disposition page and its first-level menu entry"). User rules override: no phase/plan ids, no Co-Authored-By (history has ~100 such lines), commit/push only when asked.
- Branches: feat/... fix/... merge/...; prefixes do not imply ancestry (C:\Pharma\CLAUDE.md).

## 17. Do NOT copy
1. HttpClient calls inside components.
2. toast notify / abp.message / alert / BsModal.
3. `err.error?.message` only (misses ABP message).
4. console.log noise (~140 files, ~1900 calls), including date-format.service.ts.
5. `: any` (~200 files, ~1100 hits).
6. Client-sent actor id (`ActionTakenBy` style, about 20 files; CHANGES-2026-03-24.md) - server should derive identity from session/e-signature.
7. Opening EsignatureComponent directly; credential payloads mapped by hand.
8. Hardcoded localhost URL strings (batch-manufacturing.service.ts:46,95).
9. Bootstrap `btn` buttons (~19 html), native select, raw px/hex, new !important/::ng-deep.
10. Hardcoded date formats / toLocaleString.
11. Folder names with spaces; standalone:false; dashboard sample data (app/dashboard).

## 18. Docs vs code contradictions
| Doc says | Code |
|---|---|
| All API calls use generated proxies; never hand-edit | Hand-written HttpClient services dominate; proxies show manual edits |
| Components extend AppComponentBase; paged lists extend PagedListingComponentBase | 78 extend base; 3 use paged base |
| messageDialog.warn | method is warning() |
| Example error handling `error.error?.message` | ABP shape is error.error.error.message |
| Dates moment-timezone UTC+5:45 | Angular formatDate, no moment imports, no timezone |
| BsModalService "Modal dialogs use ngx-bootstrap" (CLAUDE.md gotcha) vs later "MatDialog, BsModal legacy in account only" | self-contradiction; MatDialog is real; BsModal also in users/roles/tenants |
| Every protected route has PermissionGuard | ~60 of 103 leaf routes lack own permission |
| Feature domains list of 5 | 21 |
| design-system.md: 40px fields, Roboto | rulebook: 36px, Source Sans 3 |
| Paths ../docs/web/notification-pattern.md, ../docs/web/modules, ../docs/DATABASE.md, ../api/CLAUDE.md, ../tests/e2e | none exist at those paths (../docs/web, ../api, ../tests absent) |
| CLAUDE.md: apply schema to two UAT DBs from UI tasks | backend rule, path ../api wrong (pharma-mes-web) |

## Open points for the SDLC plan
- Decide: proxies vs hand-written services (recommend hand-written, matching newest work, and fix CLAUDE.md).
- Decide: button permission mechanism (DB registration vs PermissionNames).
- E-signature, reason dialog, single flight, required-fields and rulebook should be mandatory checklist items.
