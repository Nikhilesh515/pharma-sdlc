---
name: build-release
description: Build the Pharma MES API (PharmaSolution.Web.Host) and Angular UI for deployment from committed code, into <workspace>\builds\<date>\{api,ui}, with a caution report (DB scripts, web.config, uncommitted work). Use when asked to build, publish, package or prepare a release/deployment of the API and/or UI.
argument-hint: "[domain|ip] [api-ref] [ui-ref]"
---

# Build release

Produces deployable API and UI folders. The user copies them to the server manually. This skill never deploys.

## Arguments
`$ARGUMENTS` — optional, in any order:
- **Target**: `domain` (default) or `ip`.
  - domain: API `https://m.quest.com.np:2021`, UI `https://m.quest.com.np:2025`
  - ip: API `http://10.72.88.4:2021`, UI `http://10.72.88.4:2025`
- **Refs**: a branch or commit for the API repo, then for the UI repo. Default `HEAD` of each repo's current branch. Building another branch needs no checkout.

## Steps

1. **Preflight.** Run:
   ```
   powershell -NoProfile -ExecutionPolicy Bypass -File pharma-sdlc\skills\build-release\build-release.ps1 -Target <t> [-ApiRef <r>] [-UiRef <r>] -PreflightOnly
   ```
   Show the user, briefly: branch + commit per repo, ahead/behind origin, and that the uncommitted files listed are **not** included.
   Stop and ask only if: a ref is missing, or a repo is **behind** origin (they may need to pull first). Otherwise continue.

2. **Build.** Same command without `-PreflightOnly`, with a 600000 ms timeout. It takes several minutes. It:
   - exports committed code with `git archive` into `<workspace>\builds\_work\` (the UI export links to the real `node_modules`);
   - sets the target URLs in the exported `environment.prod.ts` and `appconfig.production.json` only, never in the repo;
   - runs `dotnet publish ... -c Release` and `npm run build`;
   - writes `<workspace>\builds\<yyyy-MM-dd>[_n]\` with `api\`, `ui\`, `_review\`, `_logs\`, `build-manifest.json` and `BUILD-NOTES.md`;
   - verifies the result and deletes the work folder.

   On `FAILED`, read the log the error names in `_logs\`, report the cause, and stop. Do not retry blindly.

3. **Report.** Read `BUILD-NOTES.md` and reply in a few lines:
   - the build folder path, plus `api\` and `ui\`;
   - branch + commit built for each;
   - any `[FAIL]` check, stated plainly;
   - **⚠ Caution** items, in this order:
     1. **DB scripts** to run on the server before starting the API (section 1). If there's no previous build, list the scripts added in recent commits yourself (`git log --name-status -- aspnet-core/src/PharmaSolution.EntityFrameworkCore/Scripts`) and say which commit range you checked.
     2. **Uncommitted / unpushed work** excluded or included.
     3. **`web.config` / `appsettings.json` changes** to merge from `_review\`.
   - the deploy order: DB scripts → stop app pool → copy `api\` → start → copy `ui\`.

## Rules
- Never checkout, switch, stash, reset or commit in either repo. Builds come from committed code only; uncommitted work is reported, never included.
- Never edit the repos' working trees. URL changes live only in the exported copy.
- Never copy to a server, never run SQL. Report the DB scripts; the user runs them.
- Never delete `<workspace>\builds\_work\` by hand while `ui-src\node_modules` still exists there. It is a junction to the real `node_modules`, and a recursive delete through it wipes the real folder. Remove the junction first with `cmd /c rmdir`.
- Previous builds are never overwritten. A second build on the same day goes to `<date>_2`.
- `build-manifest.json` is the baseline for the next build's "changed since" diffs. Don't delete old build folders without saying that.

## What lands where
| Folder | Contents | Copy to server? |
|---|---|---|
| `api\` | Web.Host publish output minus config, `*.pdb`, `Dockerfile`, `wwwroot\OrderReceipts\` (test PDFs) | Yes, as-is |
| `ui\` | `dist` minus the dev-only `appconfig.json` / `appconfig.container.json` | Yes, as-is |
| `_review\` | `web.config`, `appsettings*.json`, `log4net*.config` | **No.** Merge changes by hand. |
| `_logs\` | build and export logs | No |
