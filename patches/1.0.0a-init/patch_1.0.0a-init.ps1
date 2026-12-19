# patch_1.0.0a-init.ps1 - Create D:\AI\ProjectTemplate\ (structure + tools + New-Project)
# Target: D:\AI\ProjectTemplate (not MiniCodex). Source of tools: D:\AI\MiniCodex\tools.

$version = '1.0.0a-init'
$projectRoot = 'D:\AI\MiniCodex'
if ($PSScriptRoot) {
    $candidate = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    if (Test-Path -LiteralPath (Join-Path $candidate 'CHANGELOG.md')) { $projectRoot = $candidate }
}
Set-Location -LiteralPath $projectRoot
$patchDir = Join-Path $projectRoot ('patches\' + $version)
$backupDir = Join-Path $projectRoot ('backups\' + $version + '_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
$logPath = Join-Path $patchDir ('patch_' + $version + '.log')
$templateRoot = 'D:\AI\ProjectTemplate'

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $patchDir)) { New-Item -ItemType Directory -Path $patchDir -Force | Out-Null }

function Log {
    param([string]$Message)
    $ts = Get-Date -Format 'HH:mm:ss'
    $line = '[' + $ts + '] ' + $Message
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw ('Assert failed: ' + $Message) }
}

function Replace-Exact {
    param([string]$Path, [string]$Old, [string]$New, [switch]$BestEffort)
    $text = [System.IO.File]::ReadAllText($Path)
    $count = [regex]::Matches($text, [regex]::Escape($Old)).Count
    if ($count -eq 0 -and $BestEffort) {
        Log ('  WARN: anchor not found (best-effort): ' + (Split-Path $Path -Leaf))
        return
    }
    if ($count -ne 1) { throw ('Replace-Exact: expected 1 in ' + $Path + ', found ' + $count) }
    $text = $text.Replace($Old, $New)
    [System.IO.File]::WriteAllText($Path, $text, [System.Text.UTF8Encoding]::new($false))
    Log ('  replace-exact OK: ' + (Split-Path $Path -Leaf))
}

Write-Host '=== MiniCodex patch 1.0.0a-init STARTING ==='

# STEP 1: Verify
Log 'STEP 1: Verify'
Assert (Test-Path -LiteralPath $projectRoot) ('MiniCodex root missing: ' + $projectRoot)
Assert (Test-Path -LiteralPath (Join-Path $projectRoot 'CHANGELOG.md')) 'MiniCodex CHANGELOG.md missing'
$srcTools = Join-Path $projectRoot 'tools'
Assert (Test-Path -LiteralPath $srcTools) 'MiniCodex tools/ missing'
foreach ($t in @('accept-patch.ps1', 'Test-Patch.ps1', 'get-context.ps1', 'handoff-pack.ps1', 'PATCH_TEMPLATE.ps1')) {
    Assert (Test-Path -LiteralPath (Join-Path $srcTools $t)) ('source tool missing: ' + $t)
}
if (Test-Path -LiteralPath $templateRoot) {
    throw ('ProjectTemplate already exists: ' + $templateRoot + ' (delete manually to re-create)')
}
Assert (Test-Path -LiteralPath (Split-Path $templateRoot -Parent)) 'parent of ProjectTemplate missing'
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)

# STEP 2: Backup (CHANGELOG only)
Log 'STEP 2: Backup'
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
Copy-Item -LiteralPath $changelogPath -Destination $backupDir
Log '  backup: CHANGELOG.md'

# STEP 3: Create folder structure
Log 'STEP 3: Create folders'
foreach ($d in @('tools', 'docs', 'docs\context', 'patches', 'src')) {
    $full = Join-Path $templateRoot $d
    New-Item -ItemType Directory -Path $full -Force | Out-Null
}
Log ('  created: ' + $templateRoot + ' + 5 subdirs')

# STEP 4: Copy 5 tools
Log 'STEP 4: Copy tools'
foreach ($t in @('accept-patch.ps1', 'Test-Patch.ps1', 'get-context.ps1', 'handoff-pack.ps1', 'PATCH_TEMPLATE.ps1')) {
    Copy-Item -LiteralPath (Join-Path $srcTools $t) -Destination (Join-Path $templateRoot ('tools\' + $t))
    Log ('  copied: ' + $t)
}

# STEP 5: Parameterize accept-patch.ps1
Log 'STEP 5: parameterize accept-patch.ps1'
$apPath = Join-Path $templateRoot 'tools\accept-patch.ps1'
Replace-Exact -Path $apPath `
    -Old "[string]`$ProjectRoot = 'D:\AI\MiniCodex'" `
    -New "[string]`$ProjectRoot = (Resolve-Path (Join-Path `$PSScriptRoot '..')).Path"
Replace-Exact -Path $apPath `
    -Old '.PARAMETER ProjectRoot   Project root. Default: D:\AI\MiniCodex' `
    -New '.PARAMETER ProjectRoot   Project root. Default: auto-detect (parent of tools/).' `
    -BestEffort

# STEP 6: Parameterize get-context.ps1
Log 'STEP 6: parameterize get-context.ps1'
$gcPath = Join-Path $templateRoot 'tools\get-context.ps1'
Replace-Exact -Path $gcPath `
    -Old "[string]`$ProjectRoot = 'D:\AI\MiniCodex'" `
    -New "[string]`$ProjectRoot = (Resolve-Path (Join-Path `$PSScriptRoot '..')).Path"
Replace-Exact -Path $gcPath `
    -Old '.PARAMETER ProjectRoot   Project root. Default: D:\AI\MiniCodex' `
    -New '.PARAMETER ProjectRoot   Project root. Default: auto-detect (parent of tools/).' `
    -BestEffort

# STEP 7: Parameterize handoff-pack.ps1
Log 'STEP 7: parameterize handoff-pack.ps1'
$hpPath = Join-Path $templateRoot 'tools\handoff-pack.ps1'
Replace-Exact -Path $hpPath `
    -Old "[string]`$ProjectRoot = 'D:\AI\MiniCodex'" `
    -New "[string]`$ProjectRoot = (Resolve-Path (Join-Path `$PSScriptRoot '..')).Path"
Replace-Exact -Path $hpPath `
    -Old '.PARAMETER ProjectRoot     Project root. Default: D:\AI\MiniCodex' `
    -New '.PARAMETER ProjectRoot     Project root. Default: auto-detect (parent of tools/).' `
    -BestEffort

# STEP 8: Parameterize PATCH_TEMPLATE.ps1
Log 'STEP 8: parameterize PATCH_TEMPLATE.ps1'
$ptPath = Join-Path $templateRoot 'tools\PATCH_TEMPLATE.ps1'
Replace-Exact -Path $ptPath `
    -Old "`$projectRoot = 'D:\AI\MiniCodex'" `
    -New "`$projectRoot = (Resolve-Path (Join-Path `$PSScriptRoot '..')).Path"
Replace-Exact -Path $ptPath `
    -Old 'powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\patches\{version}\patch_{version}.ps1"' `
    -New 'powershell -ExecutionPolicy Bypass -File "patches\{version}\patch_{version}.ps1"' `
    -BestEffort
Replace-Exact -Path $ptPath `
    -Old 'powershell -ExecutionPolicy Bypass -File "D:\AI\MiniCodex\tools\accept-patch.ps1"' `
    -New 'powershell -ExecutionPolicy Bypass -File "tools\accept-patch.ps1"' `
    -BestEffort

# STEP 9: project.config.json
Log 'STEP 9: project.config.json'
$cfgContent = @'
{
  "projectName": "NewProject",
  "projectRoot": ".",
  "appCsproj": "src/App/App.csproj",
  "testsCsproj": "src/Tests/Tests.csproj",
  "patchFormatVersion": "1.0",
  "language": "ru",
  "toolsVersion": "1.0.0"
}
'@
$cfgPath = Join-Path $templateRoot 'project.config.json'
[System.IO.File]::WriteAllText($cfgPath, $cfgContent, $utf8NoBom)
Assert (Test-Path -LiteralPath $cfgPath) 'project.config.json not created'
Log '  written: project.config.json'

# STEP 10: .gitignore
Log 'STEP 10: .gitignore'
$gitignore = @'
bin/
obj/
backups/
data/
dist/
*.log
*.user
.vs/
.vscode/
packages/
project.lock.json
'@
$giPath = Join-Path $templateRoot '.gitignore'
[System.IO.File]::WriteAllText($giPath, $gitignore, $utf8NoBom)
Log '  written: .gitignore'

# STEP 11: .gitattributes
Log 'STEP 11: .gitattributes'
$gitattr = @'
* text=auto
*.ps1 text eol=crlf
*.md text eol=crlf
*.txt text eol=crlf
*.json text eol=lf
*.cs text eol=crlf
*.axaml text eol=crlf
'@
$gaPath = Join-Path $templateRoot '.gitattributes'
[System.IO.File]::WriteAllText($gaPath, $gitattr, $utf8NoBom)
Log '  written: .gitattributes'

# STEP 12: tools/New-Project.ps1
Log 'STEP 12: tools/New-Project.ps1'
$npContent = @'
# tools/New-Project.ps1 - Copy ProjectTemplate to a new project location.
# Usage: .\tools\New-Project.ps1 -Destination "D:\AI\MyProject" [-ProjectName "MyProject"]
# ASCII-only (R7).

[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Destination,
    [string]$ProjectName = ''
)

$ErrorActionPreference = 'Stop'
$templateRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

if (-not (Test-Path -LiteralPath $templateRoot)) { throw ("template root missing: " + $templateRoot) }

$destFull = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
if ($destFull -eq $templateRoot) { throw "Destination equals template root; aborting." }
if ($destFull.StartsWith($templateRoot + [IO.Path]::DirectorySeparatorChar)) { throw "Destination is inside template root; aborting." }
if (Test-Path -LiteralPath $destFull) {
    $existing = @(Get-ChildItem -LiteralPath $destFull -Force -ErrorAction SilentlyContinue)
    if ($existing.Count -gt 0) { throw ("Destination exists and is not empty: " + $destFull) }
}

if (-not $ProjectName) { $ProjectName = (Split-Path $destFull -Leaf) }

Write-Host ("Copying template -> " + $destFull)
New-Item -ItemType Directory -Path $destFull -Force | Out-Null
$items = @(Get-ChildItem -LiteralPath $templateRoot -Force)
foreach ($item in $items) {
    if ($item.Name -eq '.git') { continue }
    Copy-Item -LiteralPath $item.FullName -Destination (Join-Path $destFull $item.Name) -Recurse -Force
}

$cfgPath = Join-Path $destFull 'project.config.json'
if (Test-Path -LiteralPath $cfgPath) {
    $cfgText = [IO.File]::ReadAllText($cfgPath)
    $cfgText = $cfgText.Replace('"NewProject"', ('"' + $ProjectName + '"'))
    [IO.File]::WriteAllText($cfgPath, $cfgText, [Text.UTF8Encoding]::new($false))
}

Write-Host ""
Write-Host ("Done. Project created at: " + $destFull)
Write-Host "Next steps:"
Write-Host ("  cd " + $destFull)
Write-Host "  Read readme.txt"
Write-Host "  Create your .NET solution (src/App, src/Tests, ...) - see GETTING_STARTED.md"
Write-Host "  First patch: copy patch text -> run tools\accept-patch.ps1"
'@
$npPath = Join-Path $templateRoot 'tools\New-Project.ps1'
[System.IO.File]::WriteAllText($npPath, $npContent, $utf8NoBom)
Assert (Test-Path -LiteralPath $npPath) 'New-Project.ps1 not created'
Log '  written: tools/New-Project.ps1'

# STEP 13: .gitkeep placeholders
Log 'STEP 13: .gitkeep'
foreach ($d in @('docs\context', 'patches', 'src')) {
    $kp = Join-Path $templateRoot (Join-Path $d '.gitkeep')
    [System.IO.File]::WriteAllText($kp, '', $utf8NoBom)
}
Log '  created: 3 .gitkeep'

# STEP 14: Verify all
Log 'STEP 14: Verify'
$expected = @(
    'project.config.json', '.gitignore', '.gitattributes',
    'tools\accept-patch.ps1', 'tools\Test-Patch.ps1', 'tools\get-context.ps1',
    'tools\handoff-pack.ps1', 'tools\PATCH_TEMPLATE.ps1', 'tools\New-Project.ps1',
    'docs\context\.gitkeep', 'patches\.gitkeep', 'src\.gitkeep'
)
foreach ($rel in $expected) {
    $full = Join-Path $templateRoot $rel
    Assert (Test-Path -LiteralPath $full) ('missing: ' + $rel)
}
Log ('  all ' + $expected.Count + ' files present')

# STEP 15: Sanity - parameterized tools parse
Log 'STEP 15: parse-check tools'
foreach ($t in @('accept-patch.ps1', 'get-context.ps1', 'handoff-pack.ps1', 'PATCH_TEMPLATE.ps1', 'Test-Patch.ps1', 'New-Project.ps1')) {
    $tp = Join-Path $templateRoot ('tools\' + $t)
    $null = [ScriptBlock]::Create([System.IO.File]::ReadAllText($tp))
}
Log '  all 6 tools parse OK'

# STEP 16: CHANGELOG marker in MiniCodex (accept-patch consistency)
Log 'STEP 16: CHANGELOG marker'
$changelog = [System.IO.File]::ReadAllText($changelogPath)
$marker = '<!-- patch ' + $version + ' applied -->'
if ($changelog -match [regex]::Escape($marker)) {
    Log '  CHANGELOG marker already present, skipping'
} else {
    $dateStr = Get-Date -Format 'yyyy-MM-dd'
    $entry = "## [$version] - $dateStr`r`n`r`n### Added`r`n- D:\AI\ProjectTemplate\ structure created (5 tools, 3 configs, New-Project.ps1, 3 .gitkeep).`r`n- Tools parameterized: ProjectRoot auto-detect via `$PSScriptRoot/..` (accept-patch, get-context, handoff-pack, PATCH_TEMPLATE).`r`n- Docs (readme.txt, GETTING_STARTED.md, PATCH_FORMAT.md, MODULARIZATION.md, HANDOFF_TEMPLATE.md, HANDOFF_EXAMPLE.md, OPTIMIZATION_BACKLOG_TEMPLATE.md) - to be created from chat (R7 prohibits RU content in .ps1).`r`n`r`n$marker`r`n`r`n"
    [System.IO.File]::WriteAllText($changelogPath, $entry + $changelog, $utf8NoBom)
    $changelogVerify = [System.IO.File]::ReadAllText($changelogPath)
    Assert ($changelogVerify -match [regex]::Escape($marker)) 'CHANGELOG marker missing after write'
    Log '  CHANGELOG updated'
}

# Final
Log '=== Patch 1.0.0a-init applied ==='
Log ('Backup: ' + $backupDir)
Log ('Template root: ' + $templateRoot)
Log 'NEXT: create 7 docs files from chat (readme.txt, GETTING_STARTED.md, PATCH_FORMAT.md, MODULARIZATION.md, HANDOFF_TEMPLATE.md, HANDOFF_EXAMPLE.md, OPTIMIZATION_BACKLOG_TEMPLATE.md)'