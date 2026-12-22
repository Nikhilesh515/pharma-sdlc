# Existing Claude tooling and working practice (inventory for pharma-sdlc)
Read-only, 2026-12-22. Passwords seen in CLAUDE.md, memory and agent files are deliberately not repeated.
"M:" = memory file in ~\.claude\projects\C--Pharma\memory.

## 1. Git and versioning
- Git repos under C:\Pharma: pharma-mes (branch fix/develop/produtSetupParity), pharma-mes-web and pharma-mes-web-ui (feat/printSlipFlowFixes/QcHoldPoint), pharma-mes-docs.wiki (no commits), agentic-dev-workspace, trade-finance-knowledge-base(+.wiki). All three product repos have uncommitted work (local config, LDAP bypass files).
- C:\Pharma itself is NOT a repo: root CLAUDE.md, root .claude (2 agents, 1 skill) and C:\Pharma\docs are unversioned. C:\Pharma\pharma-sdlc exists, empty, not a repo.
- .claude/ is gitignored in web and UI, but some files are tracked anyway (agents, commands, settings.local.json, test-config.json).

## 2. Instruction files
| File | Content | Problems |
|---|---|---|
| C:\Pharma\CLAUDE.md | repo map, env, hard rules, web=EF vs desktop=SP, 7-stage FDS workflow, 3 gates, autonomous mode, coverage files | holds a test password; FDS-specific "current work" section mixed with process |
| pharma-mes-web-ui\CLAUDE.md | UI rules: rulebook, messageDialog, guards, proxies, dates, both UAT DBs | cites ../api/CLAUDE.md, ../docs/web/*, ../docs/DATABASE.md, ../tests/e2e; none exist at those paths |
| pharma-mes-web\CLAUDE.md | titled/written for the Angular app; top has "DB changes to BOTH UAT databases" | wrong stack for the API repo; says ngx-bootstrap modals (UI file says MatDialog); shows messageDialog.warn() but only warning() exists (message-dialog.service.ts:133) |
| pharma-mes\CLAUDE.md | MVP+Repository+Service, menu from frmMain.designer, messageDialog, e-sign log on every write, RowVersion, pl_combo_value | says .NET Framework (PharmaPro targets net8.0-windows); cites ../docs/desktop, MASTER-DOCUMENTATION-GUIDE.md (absent) |
| ~\.claude\CLAUDE.md, repo .claude\CLAUDE.md | graphify trigger only | |

## 3. Agents, skills, commands, hooks
| Item | Reuse verdict |
|---|---|
| C:\Pharma\.claude\agents\action-recipient-wiring.md | Strong pattern: two-call handshake (analyse+stop, then implement), file:line citations, seed-script ownership boundary (action/cycle yes, recipient assignment never), fail-closed DB guard. Domain knowledge worth moving into the sdlc KB |
| C:\Pharma\.claude\agents\mes-step-walkthrough.md | Reuse for exploration/absorption: sub-agent split (haiku UI sweep, sonnet UI->API, API->DB), read-only browser, output docs\walkthroughs\<module>\<sub>\NN-step.html (9 exist). Restarts servers itself (conflict) |
| C:\Pharma\.claude\skills\build-release | Reuse as is: builds from committed refs via git archive, DB-script/web.config caution report, never deploys |
| web-ui\.claude\agents: playwright-test, sheets-updater, sheets-watcher, spec-sync, SETUP.md, test-config.json | Google-Sheet driven Playwright suite (test2/, ~17 specs). Uses mcp__playwright__* tool names while the installed plugin exposes mcp__plugin_playwright_playwright__*; default password differs from root CLAUDE.md; needs rework before reuse |
| validation-gates.md (web and UI) | generic template, "iterate until all tests pass"; low value |
| commands\analyze-performance.md (web and UI) | 8-line stub; drop |
| .claude\skills\graphify + PreToolUse hooks "graphify hook-guard search/read" (web, UI settings.json) | only hooks present; web one hardcodes a user path. graphify-out exists in repos |
| settings.local.json files | permission allow-lists only; contain other developers' paths; mcp__serena referenced, not installed |
| ~\.claude\agents, commands, hooks | none exist |

## 4. User-level
- settings.json: model sonnet, CLAUDE_CODE_SUBAGENT_MODEL=sonnet, autoCompactWindow 1M, limits-tracker status line.
- Installed plugins: frontend-design 1.1.1, context7, playwright, limits-tracker 1.7.2 (ai-plugins marketplace, gitlab.amniltech.com), claude-security 0.13.1.
- User skills: graphify; synced Anthropic skills (docs, docx, pdf, pptx, xlsx, skill-creator, deep-research, browser etc).
- Synced (account-upload) plugins: tf-cr-intake, tf-cr-handover, tf-cr-implement: Trade Finance CR pipeline (intake/impact -> CR spec + dev/QA handover -> SRS/spec/plan -> code; two gates). Pattern reusable, content TF-specific.
- ai-plugins marketplace, available but NOT installed: keystone (SDLC on traceability matrix), amnil-abp, app-reverse-engineering, amc-support (GitLab ticket workflow), html-prototype-builder, amnil-ui-design, others.

### superpowers
NOT installed. It is only listed in the claude-plugins-official marketplace (URL source github.com/obra/superpowers, pinned sha), so no skill content is on disk. Marketplace description: brainstorming, subagent-driven development with built-in code review, systematic debugging, red/green TDD, authoring and testing skills.
Evidence teammates used it: docs\superpowers\{specs,plans} in pharma-mes (2 specs), pharma-mes-web (5 specs, 5 plans), pharma-mes-web-ui (1 spec). Plans carry "REQUIRED SUB-SKILL: superpowers:subagent-driven-development or superpowers:executing-plans", Goal/Architecture/Global Constraints and checkbox tasks. Authors in git include other developers and the user. The sdlc should decide: adopt, or stay with the four-doc phase format (do not run both).

## 5. C:\Pharma\docs: how work was produced
- FDS work: docs\FDSChanges\<master plan>.md + Phase-N-slug\ {01-FRS, 02-Implementation-Plan, 03-Phases, 04-Test-Plan, 05-Test-Results, Test-Case-Coverage.md/.html, scripts, evidence}; E2E-Test-Plan\ {01-Strategy, 02-Data-State-and-Seeding, 03-Suite, 04-Traceability, 05-Results, fixtures}.
- Same shape at scale: PM Sanitation (master plan, Phase-0..44, Knowledge-Base 00-10 + Gap-Analysis, Test-Suite, Test-Suite-V2, UAT-Deployment); Offline Data Entry (Phase-1..33, E2E-Full-Run-7..18); QC Point (developer package -> Analysis\00..07 -> master plan -> Phase-0..8, primer/slides/walkthrough HTML, rule ids QHP-* used in code, tests and reviews); Water Cycle (per-sub-module folders, Full Test Suite 00-07 with ID prefixes, layers DSK/UI/API/SQL/UNIT and Results\Step-n\).
- E2E run anatomy (Offline Data Entry\E2E-Full-Run-18): S0\ DB snapshot, seed\, locks\, cleanup\, results-<SUITE>.jsonl (one JSON line per check: id, case, expected, actual, status, evidence, t, chunk, user), run-<SUITE>.sh, run-logs-*, UI-AGENT-BRIEF.md (excellent reusable brief: browser rules, data no-touch list, SELECT-only, PAUSE protocol for writes), UI-STATE.md, E2E-Test-Results.md, Test-Case-Coverage.md/.html.
- Phase results sample (QC Point\Phase-2\05-Test-Results.md): unit counts, data check, script applied, live API explicitly "NOT proven", deviations.
- Reusable scripts:
  * docs\Offline Data Entry\E2E-Full-Run-{16,17,18}\scripts\coverage_html.py <md> <html> (~144 lines, the one CLAUDE.md names): move into pharma-sdlc.
  * docs\PM Sanitation\Test-Suite\Results\make_report.py <stepdir> (results.json -> Step report HTML+md, light/dark); per-step build.py variants.
  * C:\Pharma\.claude\skills\build-release\build-release.ps1.
  * Per-run API/UI harness .py/.js in run folders: module-specific, copied forward run to run; only the pattern is reusable.
  * Desktop UI driver "uidrive" was used for desktop testing but lived in %TEMP%\opt-uidrive, which no longer exists: the sdlc needs it rebuilt and kept in a repo. pharma-mes\PharmaPro.UIAutomation.Tests also exists.
- Test tooling in repos: web-api aspnet-core\test (PharmaSolution.Tests ~5.8k tests, ProductionCycle.Tests with 10 known Yield failures as of 2026-12-22, Web.Tests); UI Karma specs, e2e\ and test2\ Playwright; desktop ServiceLayer/Integration/UIAutomation tests.
- UI standards: pharma-mes-web-ui\docs\patterns\{ui-rulebook (with agent rules §1 and done checklist §13), ui-design-system, ui-test-checklist}.
- SQL: web API keeps ~180 script files under EntityFrameworkCore\Scripts (and DbScripts).
- Also: docs\local-config-patches (README + patches), UAT-Database-Update runbook, docs\walkthroughs.

## 6. Context from docs\trade-finance-analysis
00/01 recommend: keep C:\Pharma\CLAUDE.md stages/gates/testing; borrow indexed KB pages, change notes against existing behaviour, open-question register, state file, absorb-codebase; keep workflow+templates+scripts in one repo; script ID allocation/status checks; add Angular/.NET(ABP classic, SQL Server)/WinForms-SP extraction rules, e-sign, audit, FDS->test-case traceability. Do not copy the whole agentic engine (assumes ABP vNext/PostgreSQL; co-author trailer; broad Bash allow).

## 7. Standing rules the sdlc must encode
Process
1. Stages Explore -> Propose(G1) -> Write docs(G2) -> Implement -> Servers(G3) -> Test (API AND UI) -> Document. Silence/notification/subagent report is not consent. (CLAUDE.md)
2. Autonomous mode lifts gates only for the named scope; never lifts: no commit/push/branch ops, no extra DB writes, faithful reporting, stop on real blockers. (CLAUDE.md; M:autonomous-pm-workflow grants commit, API restart for its scope only)
3. Stop and report after every sub-phase unless autonomous (M:stop-after-each-subphase).
4. One phase / one sub-module at a time, including planning; phase folders created when the phase starts (CLAUDE.md, M:plan-one-submodule). Exception once granted: all docs first for PM phases 9-16.
5. Planning-only sessions never ask to implement (M:planning-only-role, Water Cycle).
6. Decide, do not defer or offer menus; ask only for true business/irreversible calls (M:decide-dont-defer). Note: gates and open-question register must respect this.
7. Short answers (M:prefers-short-answers).
Exploration and design
8. Sub-agents: haiku mechanical, sonnet judgement, parallel; verify their claims.
9. Find the nearest existing module on the SAME platform, record pattern (data access, transaction, concurrency, e-sign, UI) with file:line; justify deviations at G1 (CLAUDE.md, M:follow-existing-repo-patterns).
10. Web API: EF/LINQ only, no SP/raw SQL (sole exception sp_getapplock); desktop: MVP+Repository+Service with Dapper/SP (M:no-stored-procedures-in-web).
11. FDS authoritative and read-only; conflicts recorded; strings verbatim; every phase independently testable.
12. Verify branch ancestry by reflog/merge-base; confirm claims in the working tree.
Database
13. Local Quest_Updated_Backup SELECT only without permission; schema = idempotent scripts, applied to BOTH UAT DBs and verified (repo CLAUDE.md); sqlcmd -f 65001 (M:sqlcmd-utf8).
14. Action/notification: seed action+cycle only, never recipient assignment (agent file).
15. Removed objects need drop scripts once deployed (M:water-cycle note is stale about non-deployment).
Git
16. Commit/push only when asked; no Co-Authored-By/Claude-Session ever (M:no-coauthor-trailers); plain messages without phase/plan ids (M:commit-messages).
17. "Stage in batches" = stage one, stop for user to commit; never stage env/LDAP-bypass files (M:stage-one-phase).
18. Never switch/merge/rebase/reset/stash unasked; local config kept as patches (M:local-config-patches).
19. Code comments max 1-2 lines (M:short-code-comments).
Servers
20. User starts/restarts API and UI (M:user-runs-api; CLAUDE.md G3) and launches desktop app (M:user-launches-desktop-app). API cwd must be Web.Host; ng serve child survives stop; 5-min permission cache (M:local-test-run-gotchas).
Testing
21. Never ship untested; seed (with authorisation), test, restore (M:never-ship-untested).
22. Run all tests incl. discovered gaps, then report once (M:finish-all-tests); collect defects, fix in one batch (M:batch-issues).
23. UI: one navigate, clicks only, no DOM scripting, dialogs verbatim, complete flows, state user per result.
24. Seed approval = seed+verify only (M:seed-means-seed-only). Clean up only files own runs created, proven (M:cleanup-only-own-files).
25. Staging: UI clicks only, no SQL/API seeding, realistic data names (M:staging-ui-only).
26. E2E suites run sequentially, no retry scripts (M:e2e-run-suites). pl_esignature_logs is append-only; never disable trigger.
Outputs
27. 05-Test-Results when warranted; Step-<n>-Scenario.html after each sub-phase/step; Test-Case-Coverage.md + .html always; per-step Results folder with HTML+md+evidence, never passwords (M:step-results-html-report).
28. Never publish claude.ai artifacts; local files only (M:no-published-artifacts).

## 8. Conflicts to resolve in the design
| Conflict | Sides | Suggested ruling |
|---|---|---|
| Co-author trailer | harness attribution reminder, agentic commit-staged vs M:no-coauthor. Already present in history (count of matching lines in last 200 commit bodies: desktop 55, web 133, UI 107; authorship of these not checked) | memory wins; disable attribution in settings/sdlc rule |
| Server restarts | CLAUDE.md G3 + M:user-runs-api + action agent vs mes-step-walkthrough (stops/starts stale servers) and autonomous grant | ask by default; fix the agent |
| Gate cadence | CLAUDE.md 3 gates vs extra per-sub-phase stop (memory only) vs autonomous PM memory (no gates, commits) | write sub-phase stop into the sdlc; autonomy per-scope |
| Commits in autonomous mode | CLAUDE.md "Do not commit or push" vs M:autonomous-pm-workflow commit+no push | scope-specific grant only |
| Database writes | root SELECT-only vs repo CLAUDE.md "run every script on both UAT servers" and testing that seeds | explicit approval per write/environment |
| UI testing | CLAUDE.md "complete flows" vs ui-rulebook §1.5 (block non-GET, never save on shared QA DB) | by environment |
| Phase docs | "exactly these four files" vs 05, Scenario HTML, coverage md+html | state core four + conditional outputs |
| Short answers vs heavy HTML/report outputs | memory | long content in files, chat stays short |
| Never ship untested vs practice | QC Phase 2 results record unit-only/"NOT proven" paths | sdlc needs an explicit "not proven" status + seed request |
| No stored procedures vs legacy | ~10 web AppService files still use IStoredProcedureRepository | never cite as precedent |
| Credentials | plaintext test/staging passwords in CLAUDE.md, agents, memory; playwright-test default differs | keep outside the repo (env/untracked file) |
| Model | settings force sonnet sub-agents vs CLAUDE.md haiku for mechanical | state per-agent model |
| Artifacts | harness default encourages publishing vs M:no-published-artifacts | memory wins; put rule in sdlc CLAUDE.md |

Note: memory is per-user and per-machine; anything the team must follow has to move into the versioned sdlc.
