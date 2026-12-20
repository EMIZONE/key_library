<#
.SYNOPSIS
Formats, tests, bumps, builds, commits, tags and pushes a new Key Library release.

.DESCRIPTION
Runs the full release pipeline in order and stops before pushing if any step
fails:
  1. Verifies branch, target version and absence of sensitive files.
  2. Runs dart format, flutter analyze and flutter test.
  3. Bumps the version and build number in pubspec.yaml and app_version.dart.
  4. Builds the release artifact (AAB by default, APK with -Apk).
  5. Commits all pending changes as "Release vX.Y.Z" and creates the tag vX.Y.Z.
  6. Pushes main and the tag to origin.

.PARAMETER Version
Explicit x.y.z version. If omitted, the patch version is incremented.
The build number is always incremented by tool/bump_version.dart.

.PARAMETER Message
Optional short text appended to the release commit subject.

.PARAMETER SkipBuild
Skip the Flutter release build (useful for fast releases or CI-less setups).

.PARAMETER Apk
Build split release APKs instead of the default Android App Bundle (AAB).

.PARAMETER NoPush
Create the commit and tag locally without pushing to origin.

.PARAMETER DryRun
Print what would happen without modifying files or running builds.

.PARAMETER Force
Allow running from a branch other than main.

.EXAMPLE
.\tool\release.ps1

.EXAMPLE
.\tool\release.ps1 -Version 0.29.0 -Message "Dimple calibration"

.EXAMPLE
.\tool\release.ps1 -Version 0.29.0 -Apk -SkipBuild
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Version,
    [string]$Message = '',
    [switch]$SkipBuild,
    [switch]$Apk,
    [switch]$NoPush,
    [switch]$DryRun,
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

function Write-Step([string]$Text) {
    Write-Host ''
    Write-Host "==> $Text" -ForegroundColor Cyan
}

function Stop-Release([string]$Text) {
    Write-Host ''
    Write-Host "ERROR: $Text" -ForegroundColor Red
    exit 1
}

function Invoke-Tool([string]$Executable, [string[]]$Arguments) {
    Write-Host "> $Executable $($Arguments -join ' ')" -ForegroundColor DarkGray
    & $Executable @Arguments
    if ($LASTEXITCODE -ne 0) {
        Stop-Release "$Executable $($Arguments -join ' ') failed with exit code $LASTEXITCODE"
    }
}

# --- Locate project root and tools -----------------------------------------
$root = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path (Join-Path $root 'pubspec.yaml'))) {
    Stop-Release 'pubspec.yaml not found. Run this script from the project repository.'
}
Set-Location $root

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Stop-Release 'git was not found on PATH.'
}

function Resolve-FlutterTool([string]$Name) {
    if (Get-Command $Name -ErrorAction SilentlyContinue) { return $Name }
    $fallback = Join-Path $HOME "flutter\bin\$Name.bat"
    if (Test-Path $fallback) { return $fallback }
    Stop-Release "Neither '$Name' on PATH nor '$fallback' was found."
}

$dart = Resolve-FlutterTool 'dart'
$flutter = Resolve-FlutterTool 'flutter'

# --- Validate repository state ---------------------------------------------
$branch = (& git rev-parse --abbrev-ref HEAD 2>$null | Out-String).Trim()
if ($LASTEXITCODE -ne 0) { Stop-Release 'Not inside a git repository.' }
if ($branch -ne 'main' -and -not $Force) {
    Stop-Release "Current branch is '$branch'. Switch to main or pass -Force."
}

$pubspecText = [System.IO.File]::ReadAllText((Join-Path $root 'pubspec.yaml'))
$versionMatch = [regex]::Match($pubspecText, '(?m)^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$')
if (-not $versionMatch.Success) {
    Stop-Release 'Could not read version from pubspec.yaml (expected x.y.z+build).'
}
$currentVersion = "$($versionMatch.Groups[1].Value).$($versionMatch.Groups[2].Value).$($versionMatch.Groups[3].Value)"

if ([string]::IsNullOrWhiteSpace($Version)) {
    $targetVersion = "$($versionMatch.Groups[1].Value).$($versionMatch.Groups[2].Value).$([int]$versionMatch.Groups[3].Value + 1)"
} else {
    $targetVersion = $Version.Trim().TrimStart('v')
}
if ($targetVersion -notmatch '^\d+\.\d+\.\d+$') {
    Stop-Release "Invalid version '$targetVersion'. Use x.y.z, for example 0.29.0."
}
$tagName = "v$targetVersion"

$existingTag = & git rev-parse -q --verify "refs/tags/$tagName" 2>$null
if ($LASTEXITCODE -eq 0 -and $existingTag) {
    Stop-Release "Tag $tagName already exists."
}
$existingRemoteTag = & git ls-remote --tags origin "refs/tags/$tagName" 2>$null
if ($LASTEXITCODE -eq 0 -and $existingRemoteTag) {
    Stop-Release "Tag $tagName already exists on origin."
}

$pending = @(& git status --porcelain)
$sensitive = @($pending | Where-Object {
    $_ -match '(?i)(^|[\s/\\])key\.properties$' -or
    $_ -match '(?i)\.(jks|keystore)$' -or
    $_ -match '(?i)(^|[\s/\\])samples[/\\]' -or
    $_ -match '(?i)(^|[\s/\\])\.env$'
})
if ($sensitive.Count -gt 0) {
    Stop-Release "Refusing to release sensitive files: $($sensitive -join ', ')"
}

Write-Step "Release v$targetVersion (current $currentVersion, branch $branch)"
if ($pending.Count -gt 0) {
    Write-Host 'Pending changes included in this release:'
    $pending | ForEach-Object { Write-Host "  $_" }
} else {
    Write-Host 'No pending changes; only the version bump will be committed.'
}
$buildKind = if ($SkipBuild) { 'skipped' } elseif ($Apk) { 'APK (split per ABI)' } else { 'AAB' }
Write-Host "Build: $buildKind"

if ($DryRun) {
    Write-Host ''
    Write-Host 'Dry run: no files were modified and nothing was built or pushed.' -ForegroundColor Yellow
    exit 0
}

# --- Checks ----------------------------------------------------------------
Write-Step 'Formatting (dart format lib test tool)'
Invoke-Tool $dart @('format', 'lib', 'test', 'tool')

Write-Step 'Static analysis (flutter analyze)'
Invoke-Tool $flutter @('analyze')

Write-Step 'Tests (flutter test)'
Invoke-Tool $flutter @('test')

# --- Version bump ----------------------------------------------------------
Write-Step "Bumping version to $targetVersion"
Invoke-Tool $dart @('run', 'tool/bump_version.dart', $targetVersion)

$updatedText = [System.IO.File]::ReadAllText((Join-Path $root 'pubspec.yaml'))
$updatedMatch = [regex]::Match($updatedText, '(?m)^version:\s*(\d+\.\d+\.\d+\+\d+)\s*$')
if (-not $updatedMatch.Success) {
    Stop-Release 'Could not read the updated version from pubspec.yaml.'
}
$fullVersion = $updatedMatch.Groups[1].Value
$resolvedTag = "v$($fullVersion.Split('+')[0])"
if ($resolvedTag -ne $tagName) {
    Stop-Release "Version mismatch after bump: expected $tagName but pubspec has $fullVersion."
}

# --- Build -----------------------------------------------------------------
if (-not $SkipBuild) {
    if ($Apk) {
        Write-Step 'Building release APKs (split per ABI)'
        Invoke-Tool $flutter @('build', 'apk', '--release', '--split-per-abi')
        Get-ChildItem (Join-Path $root 'build\app\outputs\flutter-apk') -Filter '*-release.apk' |
            Sort-Object Name |
            ForEach-Object {
                Write-Host ("  {0} ({1:N1} MB)" -f $_.Name, ($_.Length / 1MB))
            }
    } else {
        Write-Step 'Building release App Bundle (AAB)'
        Invoke-Tool $flutter @('build', 'appbundle', '--release')
        $aab = Join-Path $root 'build\app\outputs\bundle\release\app-release.aab'
        if (Test-Path $aab) {
            $size = (Get-Item $aab).Length / 1MB
            Write-Host ("  app-release.aab ({0:N1} MB)" -f $size)
        }
    }
} else {
    Write-Host 'Skipping release build (-SkipBuild).' -ForegroundColor Yellow
}

# --- Commit, tag, push ------------------------------------------------------
Write-Step 'Committing and tagging'
Invoke-Tool git @('add', '-A')
$staged = @(& git diff --cached --name-only)
if ($staged.Count -eq 0) {
    Stop-Release 'Nothing to commit after the version bump.'
}
$subject = if ([string]::IsNullOrWhiteSpace($Message)) {
    "Release $tagName"
} else {
    "Release ${tagName}: $Message"
}
Invoke-Tool git @('commit', '-q', '-m', $subject)
$tagMessage = if ([string]::IsNullOrWhiteSpace($Message)) {
    "Release $tagName"
} else {
    "Release $tagName`n`n$Message"
}
Invoke-Tool git @('tag', '-a', $tagName, '-m', $tagMessage)
$commit = (& git rev-parse --short HEAD | Out-String).Trim()
Write-Host "Created commit $commit and tag $tagName."

if ($NoPush) {
    Write-Host 'Skipping push (-NoPush). Push later with:' -ForegroundColor Yellow
    Write-Host "  git push -u origin main"
    Write-Host "  git push origin $tagName"
} else {
    Write-Step 'Pushing main and tag to origin'
    & git push -u origin main
    if ($LASTEXITCODE -ne 0) {
        Stop-Release "Pushing main failed. The commit and tag $tagName exist locally; retry with 'git push -u origin main' and 'git push origin $tagName'."
    }
    & git push origin $tagName
    if ($LASTEXITCODE -ne 0) {
        Stop-Release "Pushing tag $tagName failed. Retry with 'git push origin $tagName'."
    }
}

Write-Host ''
Write-Host "Release $tagName ($fullVersion) completed." -ForegroundColor Green
