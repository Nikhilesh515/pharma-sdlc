# Angular UI conventions (pharma-mes-web-ui)

Binding for new work. Also apply [process](../rules/process.md), [exploration](../rules/exploration.md), [testing](../rules/testing.md), [database](../rules/database-and-deployment.md) and [git](../rules/git-and-safety.md). Paths are relative to the workspace root. Where `pharma-mes-web-ui/CLAUDE.md` disagrees with this file, this file wins.

Short names in citations: `F/` = `pharma-mes-web-ui/src/app/features/`, `S/` = `pharma-mes-web-ui/src/shared/`, `BD/` = `F/batch-disposition/`, `AS/` = `F/qc-processing/additional-sampling/`.

## Layout

- Put a screen in `F/<area>/<screen>/`, with its component, service, dialogs and specs together: `BD/work-at-risk.service.ts:65`.
- Name files and folders in kebab-case. Do not add folders with spaces or capitals.
- Import through `@app`, `@shared`, `@features`, `@env`: `BD/batch-disposition.component.ts:14`.
- Put cross-app services and utils in `S/`, and shared widgets in `pharma-mes-web-ui/src/app/shared/components/`.

## Routes and menu

- Add `RouteNames`, `PermissionNames` and the `getRouteByPermission` entry: `S/constants/route-names.constants.ts:90`, `:244`, `:525`.
- Route with `loadComponent`, both guards and `data.permission`: `pharma-mes-web-ui/src/app/app-routing.module.ts:879`. Use the `PermissionNames` constant there; that line's string literal is the old habit.
- Add a `MenuItem` using the constants: `S/services/menu-route.service.ts:565`. The route guard rejects any URL that is not in this tree (`S/auth/auth-route-guard.ts:68`).
- For a route opened only from a dialog or link, keep it in the tree with `inSidebar = false`: `S/services/menu-route.service.ts:9`.
- Set the permission on every leaf. `PermissionGuard` lets a route through when neither it nor a parent has one (`S/guards/permission.guard.ts`).

## Components

- Make components `standalone: true`: `BD/batch-disposition.component.ts:41`.
- Extend `AppComponentBase` on pages that need `messageDialog`, `isGranted` or localization: `:46`. Dialogs may inject services directly: `AS/new-request-dialog.component.ts:49`.
- Call `cdr.markForCheck()` (or `detectChanges()`) after every async assignment: `BD/batch-disposition.component.ts:121`.
- Keep state in component fields. There is no store library.

## API services

- Write one hand-written `HttpClient` service per feature: `BD/work-at-risk.service.ts:65`. Do not regenerate or extend the NSwag proxies (`npm run nswag`).
- Build the base URL from `environment.apiBaseUrl` + `/api/services/<Module>/<Controller>`: `:67`.
- Type requests and responses, and unwrap ABP's `result` in the service: `:72`.
- Never call `HttpClient` from a component.

## Dialogs and messages

- Use `MessageDialogService` for every message: `info`, `success`, `warning`, `error`, `confirm` (`S/components/message-dialog/message-dialog.service.ts:83`). There is no `warn()`.
- `warning` shows Cancel by default; pass `{ showCancel: false }` for a notice: `BD/batch-disposition.component.ts:293`.
- Refresh after the user closes the success dialog: `:189`.
- Open form dialogs with `width`, `maxWidth: '95vw'`, `autoFocus: false`, `disableClose: true`, and act on `afterClosed()`: `:160`.
- Guard a dialog holding unsaved edits with `guardDialogClose`: `F/requisition-dispensing/Select Stock/clear-area-popup/clear-area-popup.component.ts:115`.
- Wrap every save, approve and e-signed action in `SingleFlight`: `BD/batch-disposition.component.ts:242`.

## Errors

- Give every write and load an `error` handler that shows a dialog.
- Read the message with `serverErrorMessage(err, fallback)` (`S/utils/server-message.util.ts:2`). ABP puts it in `err.error.error.message`.
- For a 200 reply with `{ success: false }`, use `resultFailure(res)`: `:7`.
- Skip your dialog when `isForbiddenHandled(err)`: `F/dcp/dcp-list/dcp-list.component.ts:112`. The interceptor has already shown the 403.
- Clear loading flags in `finalize()`: `:104`.

## E-signature

- Call `ButtonSecurityService.authorize({ moduleName, buttonName, actionLabel, esignatureData })`: `F/dcp/shared/dcp-esign.helper.ts:37`. Never open `EsignatureComponent` yourself.
- `moduleName` is the form name (`'Dcp.List'`, `:11`). The (form, button) pair must be registered in the database, or nothing is signed (`S/services/button-security.service.ts:115`).
- Proceed only when `authorized`, and send `credentialFrom(auth)` in the business request so the server validates it: `AS/additional-sampling.component.ts:152`.
- For multipart requests use `appendSignature(form, credential)`: `BD/work-at-risk.service.ts:89`.
- For reject, revert and return use `ReasonAuthorizeService.run` (reason, optional confirm, signature): `AS/additional-sampling.component.ts:168`.

## Forms and validation

- Keep submit enabled while fields are empty; validate on click: `AS/new-request-dialog.component.ts:101`.
- With plain `ngModel` fields, `validateRequired` (`S/helpers/required-fields.ts:16`) gives per-field messages. No screen calls it yet, and `.field-error` is not a global class: style it in the component (`AS/new-request-dialog.component.scss:18`).
- With reactive forms, use `markAllAsTouched()` and `mat-error`.
- Disable a button for state or permission only, and put the reason in a tooltip on a wrapper span: `AS/additional-sampling.component.html:51`.
- Use `mat-form-field appearance="outline"` and `mat-select`, not native controls.

## Tables and paging

- Use `app-table-with-filters` with `TableColumn[]` (`AS/additional-sampling.component.html:20`), or `mat-table` with `appColumnFilter` (`F/dcp/dcp-list/dcp-list.component.html:18`).
- Every data table has the column filter row.
- For server paging, pass skip and take to the API and handle `mat-paginator`'s `(page)`: `F/dcp/dcp-list/dcp-list.component.ts:103`, `:121`. Default page size is 10.
- The column filter on a server-paged table searches loaded rows only; say so in the change report.

## Button permissions

- Gate action buttons on database registration with `UIPermissionService.checkPermissionsForComponent`: `F/dcp/dcp-list/dcp-list.component.ts:69`, bound as `[disabled]="!isAuthorizedCreateBtn"` (`dcp-list.component.html:69`).
- Pass the change detector as the last argument. An unregistered button, or a failed check, stays disabled (`S/services/ui-permission.service.ts:59`, `:83`).
- Ship the registration as a script to both UAT databases ([database](../rules/database-and-deployment.md)).
- Use `PermissionNames` for routes and menu.
- `BD/` and `AS/` gate buttons with `isGranted(PermissionNames...)` (`BD/batch-disposition.component.ts:146`). Do not copy that part. The API checks signed actions against the database button grant (`pharma-mes-web/aspnet-core/src/PharmaSolution.ProductionCycle/AdditionalSampling/AdditionalSamplingAppService.cs:201`), so gate the button on the same grant. Record any mismatch in the plan.

## Styling

- Follow [ui-rulebook.md](../../pharma-mes-web-ui/docs/patterns/ui-rulebook.md) and run its section 13 checklist. It supersedes parts of `ui-design-system.md`.
- Use the tokens and component SCSS. Add no `!important`, `::ng-deep`, raw hex or Bootstrap `btn` buttons.

## Dates

- Format with `DateFormatService.formatDateTime` / `formatDateOnly`: `AS/additional-sampling.component.ts:199`.
- Show empty values as blank or `-`, never a raw ISO string: `BD/batch-disposition.component.ts:297`.
- For `datetime-local` inputs use `toDateTimeLocalInput`: `S/utils/date-time-local.util.ts:2`.
- Do not use `toLocale*String` or literal `| date:` formats. `DateFormatService` uses Angular `formatDate` in browser local time, not moment.

## Tests and lint

- Ship Karma/Jasmine specs for the component and the service: `BD/work-at-risk.service.spec.ts`, `AS/additional-sampling.component.spec.ts`.
- Assert the URL, method and body with `HttpTestingController`: `BD/work-at-risk.service.spec.ts:21`.
- `npm run test:one` runs only listed specs. Add new ones to `pharma-mes-web-ui/angular.json:182` and `pharma-mes-web-ui/src/tsconfig.spec.single.json`.
- Run `npm run lint` (TSLint, 140 columns). Specs do not replace [API and UI testing](../rules/testing.md).

## Exemplar screens

- `AS/`: filtered list, row selection, state-gated actions, e-signature, reason then sign.
- `BD/`: master selectors, form dialogs, multipart signed write, hand-written service.
- `F/dcp/`: server paging, registered buttons, shared e-signature helper.

Each is an example only for the points cited above.

## Do not copy

- `HttpClient` in components, or new NSwag proxy use.
- `abp.notify`, `abp.message`, `this.notify`, `alert()`, `confirm()`, `BsModalService`.
- `error.error?.message` alone, which misses the ABP message. Private `fail()` chains in exemplars predate the helper (`BD/batch-disposition.component.ts:314`).
- Opening `EsignatureComponent` directly, or mapping credential fields by hand.
- A client-supplied actor id; the server takes identity from the session or signature.
- `console.log`, `: any` (including `auth: any` in the exemplars), hardcoded URLs.
- `standalone: false`, native `<select>`, hardcoded date formats, `app/dashboard` sample data.
