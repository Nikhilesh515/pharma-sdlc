<#
  Builds the Pharma MES API (PharmaSolution.Web.Host) and UI (pharma-mes-web-ui) from COMMITTED code
  into <workspace>\builds\<date>\{api,ui,_review,_logs}. Never touches working trees, branches or databases.
  Usage: build-release.ps1 [-Target domain|ip] [-ApiRef <branch/commit>] [-UiRef <branch/commit>] [-PreflightOnly]
#>
param(
    [ValidateSet('domain', 'ip')] [string]$Target = 'domain',
    [string]$ApiRef = 'HEAD',
    [string]$UiRef = 'HEAD',
    [switch]$PreflightOnly
)

$ErrorActionPreference = 'Stop'
$Root = (Get-Location).Path
if (-not (Test-Path (Join-Path $Root 'pharma-mes-web'))) { throw 'Run this from the workspace root (the folder that holds pharma-mes-web).' }
$ApiRepo = Join-Path $Root 'pharma-mes-web'
$UiRepo = Join-Path $Root 'pharma-mes-web-ui'
$BuildsRoot = Join-Path $Root 'builds'
$ScriptsPath = 'aspnet-core/src/PharmaSolution.EntityFrameworkCore/Scripts'
$HostPath = 'aspnet-core/src/PharmaSolution.Web.Host'

$Targets = @{
    domain = @{ Api = 'https://m.quest.com.np:2021'; App = 'https://m.quest.com.np:2025'; Forbidden = @('10.72.88.4', 'localhost:44311', 'localhost:4200') }
    ip     = @{ Api = 'http://10.72.88.4:2021'; App = 'http://10.72.88.4:2025'; Forbidden = @('m.quest.com.np', '10.72.88.4:20211', 'localhost:44311', 'localhost:4200') }
}
$T = $Targets[$Target]
$Utf8 = New-Object System.Text.UTF8Encoding($false)
$script:failed = $false

function Invoke-Git([string]$Repo, [string[]]$GitArgs) {
    $ErrorActionPreference = 'Continue'   # PS 5.1 turns native stderr into errors under Stop
    $out = & git -C $Repo @GitArgs 2>$null
    if ($LASTEXITCODE -ne 0) { return $null }
    return $out
}

# Native tools run through cmd so PS 5.1 never wraps their stderr; full output goes to a log file.
function Invoke-Logged([string]$CmdLine, [string]$Log, [string]$Fail) {
    $ErrorActionPreference = 'Continue'
    cmd /c "$CmdLine > `"$Log`" 2>&1"
    if ($LASTEXITCODE -ne 0) { throw "$Fail (see $Log)" }
}

function Get-RepoInfo([string]$Repo, [string]$Ref) {
    $commit = Invoke-Git $Repo @('rev-parse', '--verify', "$Ref^{commit}")
    if (-not $commit) { throw "Ref '$Ref' not found in $Repo" }
    $branch = if ($Ref -eq 'HEAD') { Invoke-Git $Repo @('branch', '--show-current') } else { $Ref }
    $subject = Invoke-Git $Repo @('log', '-1', '--format=%h %ad %s', '--date=short', $commit)
    $ahead = $null; $behind = $null
    if ($branch -and (Invoke-Git $Repo @('rev-parse', '--verify', "origin/$branch"))) {
        $counts = (Invoke-Git $Repo @('rev-list', '--left-right', '--count', "$commit...origin/$branch")) -split '\s+'
        $ahead = [int]$counts[0]; $behind = [int]$counts[1]
    }
    $dirty = @(Invoke-Git $Repo @('status', '--short') | Where-Object { $_ })
    [pscustomobject]@{ Repo = $Repo; Ref = $Ref; Branch = "$branch"; Commit = "$commit"; Subject = "$subject"; Ahead = $ahead; Behind = $behind; Dirty = $dirty }
}

function Format-Sync($i) {
    if ($null -eq $i.Ahead) { return 'no origin branch to compare' }
    return "$($i.Ahead) ahead / $($i.Behind) behind origin/$($i.Branch) (as of last fetch)"
}

# ---------- Preflight ----------
foreach ($tool in 'git', 'dotnet', 'node', 'npm', 'tar', 'curl.exe') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "$tool not found on PATH" }
}
$api = Get-RepoInfo $ApiRepo $ApiRef
$ui = Get-RepoInfo $UiRepo $UiRef
if (-not (Test-Path (Join-Path $UiRepo 'node_modules'))) { throw "node_modules missing in $UiRepo - run npm install there first" }

Write-Output "PREFLIGHT  target=$Target  api=$($T.Api)  app=$($T.App)"
foreach ($i in $api, $ui) {
    Write-Output ("{0}: branch={1} commit={2}" -f (Split-Path $i.Repo -Leaf), $i.Branch, $i.Subject)
    Write-Output ("  sync: {0}" -f (Format-Sync $i))
    Write-Output ("  uncommitted (NOT included): {0}" -f $i.Dirty.Count)
    $i.Dirty | ForEach-Object { Write-Output "    $_" }
}
if ($PreflightOnly) { return }

# ---------- Output folders ----------
$date = Get-Date -Format 'yyyy-MM-dd'
$outDir = Join-Path $BuildsRoot $date
$n = 2
while (Test-Path $outDir) { $outDir = Join-Path $BuildsRoot "${date}_$n"; $n++ }
$work = Join-Path $BuildsRoot ('_work\' + (Split-Path $outDir -Leaf))
$apiOut = Join-Path $outDir 'api'; $uiOut = Join-Path $outDir 'ui'
$reviewOut = Join-Path $outDir '_review'; $logs = Join-Path $outDir '_logs'
New-Item -ItemType Directory -Force $apiOut, $uiOut, $reviewOut, $logs, $work | Out-Null
$nmLink = Join-Path $work 'ui-src\node_modules'

# Previous build = latest other manifest
$prev = Get-ChildItem $BuildsRoot -Directory | Where-Object { $_.Name -ne '_work' -and $_.FullName -ne $outDir } |
    ForEach-Object { Join-Path $_.FullName 'build-manifest.json' } | Where-Object { Test-Path $_ } |
    ForEach-Object { Get-Content $_ -Raw | ConvertFrom-Json } | Sort-Object { $_.builtAt } | Select-Object -Last 1

try {
    # ---------- Export committed code ----------
    Write-Output "EXPORT  committed code -> $work"
    $apiSrc = Join-Path $work 'api-src'; $uiSrc = Join-Path $work 'ui-src'
    New-Item -ItemType Directory -Force $apiSrc, $uiSrc | Out-Null
    $apiTar = Join-Path $work 'api.tar'; $uiTar = Join-Path $work 'ui.tar'
    Invoke-Logged "git -C `"$ApiRepo`" archive --format=tar -o `"$apiTar`" $($api.Commit) aspnet-core" (Join-Path $logs 'export-api.log') 'git archive (api) failed'
    Invoke-Logged "tar -xf `"$apiTar`" -C `"$apiSrc`"" (Join-Path $logs 'untar-api.log') 'untar (api) failed'
    Invoke-Logged "git -C `"$UiRepo`" archive --format=tar -o `"$uiTar`" $($ui.Commit)" (Join-Path $logs 'export-ui.log') 'git archive (ui) failed'
    Invoke-Logged "tar -xf `"$uiTar`" -C `"$uiSrc`"" (Join-Path $logs 'untar-ui.log') 'untar (ui) failed'
    New-Item -ItemType Junction -Path $nmLink -Target (Join-Path $UiRepo 'node_modules') | Out-Null

    # ---------- Point the exported UI (not the repo) at the target ----------
    $envFile = Join-Path $uiSrc 'src\environments\environment.prod.ts'
    $cfgFile = Join-Path $uiSrc 'src\assets\appconfig.production.json'
    $envText = [IO.File]::ReadAllText($envFile) -replace "apiBaseUrl:\s*'[^']*'", "apiBaseUrl: '$($T.Api)'"
    [IO.File]::WriteAllText($envFile, $envText, $Utf8)
    $cfgText = [IO.File]::ReadAllText($cfgFile)
    $cfgText = $cfgText -replace '"remoteServiceBaseUrl":\s*"[^"]*"', ('"remoteServiceBaseUrl": "' + $T.Api + '"')
    $cfgText = $cfgText -replace '"appBaseUrl":\s*"[^"]*"', ('"appBaseUrl": "' + $T.App + '"')
    [IO.File]::WriteAllText($cfgFile, $cfgText, $Utf8)

    # ---------- Build API ----------
    Write-Output 'BUILD API  dotnet publish PharmaSolution.Web.Host -c Release'
    $apiPub = Join-Path $work 'api-publish'
    $proj = Join-Path $apiSrc 'aspnet-core\src\PharmaSolution.Web.Host\PharmaSolution.Web.Host.csproj'
    Invoke-Logged "dotnet publish `"$proj`" -c Release -o `"$apiPub`" -nologo" (Join-Path $logs 'api-build.log') 'dotnet publish failed'

    # ---------- Build UI ----------
    Write-Output 'BUILD UI  npm run build (production)'
    Push-Location $uiSrc
    try { Invoke-Logged 'npm run build' (Join-Path $logs 'ui-build.log') 'npm run build failed' }
    finally { Pop-Location }

    # ---------- Lay out: review files apart, copy folders clean ----------
    $reviewNames = 'web.config', 'appsettings.json', 'appsettings.Development.json', 'appsettings.Staging.json', 'appsettings.Production.json', 'log4net.config', 'log4net.Production.config'
    foreach ($f in $reviewNames) { $p = Join-Path $apiPub $f; if (Test-Path $p) { Move-Item $p $reviewOut } }
    Remove-Item (Join-Path $apiPub 'wwwroot\OrderReceipts') -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $apiPub 'Dockerfile') -Force -ErrorAction SilentlyContinue
    Get-ChildItem $apiPub -Filter *.pdb -Recurse | Remove-Item -Force
    Copy-Item (Join-Path $apiPub '*') $apiOut -Recurse -Force

    $uiDist = Join-Path $uiSrc 'dist'
    if (Test-Path (Join-Path $uiDist 'browser\index.html')) { $uiDist = Join-Path $uiDist 'browser' }
    Copy-Item (Join-Path $uiDist '*') $uiOut -Recurse -Force
    Remove-Item (Join-Path $uiOut 'assets\appconfig.json'), (Join-Path $uiOut 'assets\appconfig.container.json') -Force -ErrorAction SilentlyContinue

    # ---------- Verify ----------
    $checks = New-Object System.Collections.Generic.List[object]
    $dlls = 'Application', 'Core', 'EntityFrameworkCore', 'OrderCycle', 'ProductionCycle', 'Shared', 'Web.Core', 'Web.Host'
    $missing = @($dlls | Where-Object { -not (Test-Path (Join-Path $apiOut "PharmaSolution.$_.dll")) })
    $checks.Add([pscustomobject]@{ Name = 'API: all 8 PharmaSolution DLLs present'; Ok = ($missing.Count -eq 0); Detail = $(if ($missing) { 'missing: ' + ($missing -join ', ') } else { 'ok' }) })

    $js = Get-ChildItem $uiOut -Filter *.js
    $hasApi = [bool]($js | Select-String -SimpleMatch $T.Api -List)
    $checks.Add([pscustomobject]@{ Name = "UI bundle uses $($T.Api)"; Ok = $hasApi; Detail = $(if ($hasApi) { 'found' } else { 'NOT found in any .js' }) })
    # A match inside a console.log(...) message is only log text, not a call; it is reported but does not fail.
    foreach ($bad in $T.Forbidden) {
        $real = @(); $logOnly = 0
        foreach ($f in ($js | Select-String -SimpleMatch $bad -List)) {
            $text = [IO.File]::ReadAllText($f.Path)
            foreach ($m in [regex]::Matches($text, [regex]::Escape($bad))) {
                $before = $text.Substring([Math]::Max(0, $m.Index - 200), [Math]::Min(200, $m.Index))
                $lastLog = $before.LastIndexOf('console.log(')
                if ($lastLog -ge 0 -and $before.Substring($lastLog) -notmatch '\)[,;]') { $logOnly++ } else { $real += $f.Filename }
            }
        }
        $real = @($real | Select-Object -Unique)
        $detail = if ($real) { 'USED in: ' + ($real -join ', ') } elseif ($logOnly) { "ok (only in $logOnly console.log message(s))" } else { 'ok' }
        $checks.Add([pscustomobject]@{ Name = "UI bundle free of '$bad'"; Ok = ($real.Count -eq 0); Detail = $detail })
    }
    $cfg = Get-Content (Join-Path $uiOut 'assets\appconfig.production.json') -Raw | ConvertFrom-Json
    $checks.Add([pscustomobject]@{ Name = 'UI appconfig.production.json'; Ok = ($cfg.remoteServiceBaseUrl -eq $T.Api -and $cfg.appBaseUrl -eq $T.App); Detail = "remoteServiceBaseUrl=$($cfg.remoteServiceBaseUrl), appBaseUrl=$($cfg.appBaseUrl)" })

    $probe = Join-Path $work 'probe.tmp'
    foreach ($u in "$($T.Api)/AbpUserConfiguration/GetAll", "$($T.App)/assets/appconfig.production.json") {
        $code = & curl.exe -sk -m 15 -o $probe -w '%{http_code}' $u
        $checks.Add([pscustomobject]@{ Name = "Server reachable: $u"; Ok = ($code -eq '200'); Detail = "HTTP $code" })
    }

    # ---------- Changes since the previous build ----------
    $since = $null; $sqlChanges = @(); $webCfgDiff = ''; $appsettingsDiff = ''
    if ($prev -and $prev.api.commit -and (Invoke-Git $ApiRepo @('rev-parse', '--verify', "$($prev.api.commit)^{commit}"))) {
        $since = "$($prev.api.commit)"
        $sqlChanges = @(Invoke-Git $ApiRepo @('diff', '--name-status', "$since..$($api.Commit)", '--', $ScriptsPath) | Where-Object { $_ })
        $webCfgDiff = (Invoke-Git $ApiRepo @('diff', "$since..$($api.Commit)", '--', "$HostPath/web.config")) -join "`n"
        $appsettingsDiff = (Invoke-Git $ApiRepo @('diff', "$since..$($api.Commit)", '--', "$HostPath/appsettings.json")) -join "`n"
    }
    $allPassed = -not ($checks | Where-Object { -not $_.Ok })

    # ---------- Manifest ----------
    $manifest = [ordered]@{
        builtAt = (Get-Date).ToString('s'); target = $Target; apiUrl = $T.Api; appUrl = $T.App
        api = [ordered]@{ branch = $api.Branch; ref = $api.Ref; commit = $api.Commit; subject = $api.Subject }
        ui  = [ordered]@{ branch = $ui.Branch; ref = $ui.Ref; commit = $ui.Commit; subject = $ui.Subject }
        previousBuild = $(if ($prev) { $prev.builtAt } else { $null })
        checksPassed = [bool]$allPassed
    }
    [IO.File]::WriteAllText((Join-Path $outDir 'build-manifest.json'), ($manifest | ConvertTo-Json -Depth 5), $Utf8)

    # ---------- BUILD-NOTES.md ----------
    $md = New-Object System.Collections.Generic.List[string]
    $tick = [char]96
    function Code([string]$s) { return "$tick$s$tick" }
    $md.Add("# Build $(Split-Path $outDir -Leaf) - target: $Target")
    $md.Add('')
    $md.Add('| | Branch | Commit | Sync |')
    $md.Add('|---|---|---|---|')
    $md.Add("| API | $($api.Branch) | $($api.Subject) | $(Format-Sync $api) |")
    $md.Add("| UI | $($ui.Branch) | $($ui.Subject) | $(Format-Sync $ui) |")
    $md.Add('')
    $md.Add("API URL: $($T.Api) | UI URL: $($T.App)")
    $md.Add('')
    $md.Add('## Checks')
    foreach ($c in $checks) { $md.Add(('- {0} {1} - {2}' -f $(if ($c.Ok) { '[PASS]' } else { '[FAIL]' }), $c.Name, $c.Detail)) }
    $md.Add('')
    $md.Add('## CAUTION')
    $md.Add('')
    $md.Add('### 1. Database scripts - run on the server DB BEFORE starting the new API')
    if (-not $since) { $md.Add("- No previous build to compare against. Check manually which scripts in $(Code 'EntityFrameworkCore/Scripts') the server DB has not had.") }
    elseif ($sqlChanges.Count -eq 0) { $md.Add("- None added or changed since the previous build ($($since.Substring(0,8))).") }
    else {
        $md.Add("Added/changed since the previous build ($($since.Substring(0,8))). EF reads every mapped column - a missing column breaks the API.")
        $sqlChanges | ForEach-Object { $md.Add("- $(Code $_)") }
    }
    $md.Add('')
    $md.Add('### 2. Not included in this build')
    foreach ($i in $api, $ui) {
        $name = Split-Path $i.Repo -Leaf
        if ($i.Dirty.Count -gt 0) { $md.Add("- **$name** uncommitted files (excluded):"); $i.Dirty | ForEach-Object { $md.Add("  - $(Code $_)") } }
        else { $md.Add("- **$name**: no uncommitted files.") }
        if ($i.Behind -gt 0) { $md.Add("  - **Behind origin by $($i.Behind) commit(s)** - pull/merge first if those should ship.") }
        if ($i.Ahead -gt 0) { $md.Add("  - Ahead of origin by $($i.Ahead) commit(s) - these unpushed commits ARE included.") }
    }
    $md.Add('')
    $md.Add("### 3. $(Code '_review\') - do NOT copy blindly")
    $md.Add("- $(Code 'appsettings*.json'), $(Code 'log4net*.config'): keep the server's own copies. Here for reference only.")
    if (-not $since) { $md.Add("- $(Code 'web.config'): no baseline - compare with the server's copy and merge any new blocks.") }
    elseif ($webCfgDiff) { $md.Add("- $(Code 'web.config') CHANGED since the previous build - merge into the server's copy:"); $md.Add('```diff'); $md.Add($webCfgDiff); $md.Add('```') }
    else { $md.Add("- $(Code 'web.config'): unchanged since the previous build - keep the server's copy.") }
    if ($since -and $appsettingsDiff) { $md.Add("- $(Code 'appsettings.json') CHANGED since the previous build - the server's copy may need these keys:"); $md.Add('```diff'); $md.Add($appsettingsDiff); $md.Add('```') }
    $md.Add('')
    $md.Add('### 4. Deploy order')
    $md.Add('1. Run the DB scripts from section 1 on the server database.')
    $md.Add('2. Stop the API IIS app pool (DLLs are locked while it runs).')
    $md.Add("3. Copy $(Code 'api\*') over the API site folder. Merge $(Code 'web.config') if section 3 says so.")
    $md.Add("4. Start the app pool and open $(Code ($T.Api + '/swagger')).")
    $md.Add("5. Copy $(Code 'ui\*') over the UI site folder. Hard-refresh the browser.")
    $md.Add('')
    $md.Add('### 5. Safe to ignore')
    $md.Add('- Old DLLs on the server that are not in this build (EF Design, Mono.TextTemplating, Microsoft.Identity.Client*) are harmless - leave them.')
    $md.Add('')
    $md.Add('## Removed on purpose')
    $md.Add("- api: $(Code 'appsettings*.json'), $(Code 'log4net*.config'), $(Code 'web.config') (moved to $(Code '_review\')), $(Code 'wwwroot\OrderReceipts\') (test PDFs), $(Code 'Dockerfile'), $(Code '*.pdb').")
    $md.Add("- ui: $(Code 'assets\appconfig.json'), $(Code 'assets\appconfig.container.json') (dev-only, never loaded in production).")
    [IO.File]::WriteAllLines((Join-Path $outDir 'BUILD-NOTES.md'), $md, $Utf8)

    Write-Output "DONE  $outDir"
    $checks | ForEach-Object { Write-Output ('  {0} {1} - {2}' -f $(if ($_.Ok) { 'PASS' } else { 'FAIL' }), $_.Name, $_.Detail) }
    if ($since) { Write-Output "  SQL scripts changed since previous build: $($sqlChanges.Count)" } else { Write-Output '  No previous build manifest - DB scripts must be checked manually' }
}
catch {
    Write-Output "FAILED: $($_.Exception.Message)"
    Write-Output "Partial output and logs left at $outDir"
    $script:failed = $true
}
finally {
    if (Test-Path $nmLink) { cmd /c rmdir "$nmLink" | Out-Null }   # removes the junction only
    # Never recurse-delete while the junction exists: that would delete the real node_modules.
    if ((Test-Path $work) -and -not (Test-Path $nmLink)) { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
    $wr = Join-Path $BuildsRoot '_work'
    if ((Test-Path $wr) -and -not (Get-ChildItem $wr)) { Remove-Item $wr -Force }
}
if ($script:failed) { exit 1 }
