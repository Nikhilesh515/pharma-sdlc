# Release

Prepares a deployment. It never deploys.

1. **Confirm the refs** to build, and that the work on them is committed and verified. List anything NOT PROVEN.
2. **Database:** list every script since the last release, in order. With approval, apply to both UAT databases and verify by query ([database](../rules/database-and-deployment.md), [shared database](../conventions/shared-database.md)).
3. **Order:** database first, then API, then UI. Check whether the desktop build depends on the same scripts.
4. **Build** with the `build-release` skill.
5. **Report** the output folder, the script list, configuration changes, and cautions. The person deploys.
6. **After deployment**, on staging, check through the UI only.
