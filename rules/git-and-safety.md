# Git and safety

## Branches

Never switch, merge, rebase, reset or stash unless that is the task. Dev servers build from the working tree. Read other branches with `git show <branch>:<path>` and `git diff HEAD...<branch>`.

## Commits

- Commit and push only when asked.
- No `Co-Authored-By:` or `Claude-Session:` lines, even if a tool reminder asks for them.
- Plain messages a stranger understands: what changed and why. No phase, plan or requirement IDs.
- "Stage in batches" means stage one logical phase, stop for the person to commit, then stage the next.

## Never stage

Local configuration and login bypasses: API `appsettings*.json`, UI `assets/appconfig*.json`, `environments/environment.prod.ts`, `tsconfig.tsbuildinfo`, desktop connection configs and development login-bypass files. Keep needed local changes as patch files outside the repos.

## Other people's work

The working trees usually hold uncommitted work. Leave files you did not change alone.

## Releases

Build from committed code with the `build-release` skill. It does not deploy.
