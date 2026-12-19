# patch_0.8.23b-nuget-audit-off.ps1 - Add Directory.Build.props with NuGetAudit=false (R33 for dotnet run)
$version     = '0.8.23b-nuget-audit-off'
$projectRoot = 'D:\AI\MiniCodex'
$patchDir    = Join-Path $projectRoot ('patches\' + $version)
$backupDir   = Join-Path $patchDir 'backup'
$logPath     = Join-Path $patchDir ('patch_' + $version + '.log')

$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $projectRoot

Write-Host "=== MiniCodex patch $version STARTING ==="

if (-not (Test-Path -LiteralPath $patchDir))  { New-Item -ItemType Directory -Path $patchDir  | Out-Null }
if (-not (Test-Path -LiteralPath $backupDir)) { New-Item -ItemType Directory -Path $backupDir | Out-Null }

function Write-LogLine {
    param([string]$Text)
    $stamp = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    $line  = "[$stamp] $Text"
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

function Assert-True {
    param([string]$Label, [bool]$Condition)
    if (-not $Condition) {
        Write-LogLine ("ASSERT FAILED: " + $Label)
        throw $Label
    }
}

# ---------- STEP 1: pre-flight ----------
Write-LogLine 'STEP 1: pre-flight'
$dbpPath  = Join-Path $projectRoot 'Directory.Build.props'
$chgPath  = Join-Path $projectRoot 'CHANGELOG.md'
Assert-True 'CHANGELOG.md exists' (Test-Path -LiteralPath $chgPath)

$dbeExists = Test-Path -LiteralPath $dbpPath
Write-LogLine ("  Directory.Build.props exists = " + $dbeExists)
if ($dbeExists) {
    $existing = [System.IO.File]::ReadAllText($dbpPath)
    Write-LogLine ("  Directory.Build.props len = " + $existing.Length)
    if ($existing.Contains('<NuGetAudit>false</NuGetAudit>')) {
        Write-LogLine '  NuGetAudit=false already set -- no-op'
        Write-Host "=== MiniCodex patch $version DONE (no-op) ==="
        return
    }
}

# ---------- STEP 2: backup ----------
Write-LogLine 'STEP 2: backup'
if ($dbeExists) {
    Copy-Item -LiteralPath $dbpPath -Destination (Join-Path $backupDir 'Directory.Build.props.bak') -Force
    Write-LogLine '  backed up Directory.Build.props'
}
Copy-Item -LiteralPath $chgPath -Destination (Join-Path $backupDir 'CHANGELOG.md.bak') -Force
Write-LogLine '  backed up CHANGELOG.md'

# ---------- STEP 3: write Directory.Build.props ----------
Write-LogLine 'STEP 3: write Directory.Build.props'
$dbpContent = @'
<Project>
  <PropertyGroup>
    <!-- R33-extended: skip NuGet vulnerability audit at build/run time.
         Prevents ~150s timeouts + NU1900 warnings when api.nuget.org is unreachable. -->
    <NuGetAudit>false</NuGetAudit>
  </PropertyGroup>
</Project>
'@
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($dbpPath, $dbpContent, $utf8)
Write-LogLine '  Directory.Build.props written'

# ---------- STEP 4: build gatekeeper (R22 + R33) ----------
Write-LogLine 'STEP 4: build'
$appCsproj = 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj'
Assert-True 'App.csproj exists' (Test-Path -LiteralPath $appCsproj)
$buildOut = & dotnet build $appCsproj -c Debug -p:NuGetAudit=false 2>&1 | Out-String
Write-LogLine ("build output:`n" + $buildOut)
if ($LASTEXITCODE -ne 0) { throw 'build failed' }
if ([regex]::Matches($buildOut, 'warning\s+NU1900').Count -gt 0) {
    Write-LogLine '  WARN: NU1900 still present (expected: none after audit off)'
} else {
    Write-LogLine '  build OK (no NU1900)'
}

# ---------- STEP 5: CHANGELOG ----------
Write-LogLine 'STEP 5: CHANGELOG'
$today = (Get-Date).ToString('yyyy-MM-dd')
$chgEntry = @'


## 0.8.23b-nuget-audit-off - __DATE__

### Changed
- Added root Directory.Build.props with <NuGetAudit>false</NuGetAudit>. Disables package vulnerability lookup that produced NU1900 warnings and ~150s timeouts during dotnet run when api.nuget.org was unreachable.
- Extends R33 from patch-build to dev-run (dotnet run without -p:NuGetAudit=false is now fast).

<!-- patch 0.8.23b-nuget-audit-off applied -->

'@
$chgEntry = $chgEntry.Replace('__DATE__', $today)
$chgRaw = [System.IO.File]::ReadAllText($chgPath)
$nl = "`n"; if ($chgRaw.Contains("`r`n")) { $nl = "`r`n" }
$entry = $chgEntry.Replace("`r`n", "`n").Replace("`n", $nl)
$utf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($chgPath, ($chgRaw.TrimEnd("`r","`n") + $entry), $utf8)
Write-LogLine '  CHANGELOG updated'

# ---------- STEP 6: summary ----------
Write-LogLine 'STEP 6: summary'
Write-LogLine '  files changed:'
Write-LogLine '    Directory.Build.props (new)'
Write-LogLine '    CHANGELOG.md'
Write-Host "=== MiniCodex patch $version DONE ==="