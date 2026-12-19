# patch_0.8.21-fix-about-version.ps1 - Add IncludeSourceRevisionInInformationalVersion=false
Write-Host "=== MiniCodex patch 0.8.21-fix-about-version STARTING ==="
$ErrorActionPreference = 'Stop'

$version = '0.8.21-fix-about-version'
$projectRoot = 'D:\AI\MiniCodex'
if (-not (Test-Path -LiteralPath $projectRoot)) {
    $projectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
}
Set-Location -LiteralPath $projectRoot

$patchDir      = Join-Path $projectRoot "patches\$version"
$backupDir     = Join-Path $patchDir 'backup'
$logPath       = Join-Path $patchDir "patch_$version.log"
$changelogPath = Join-Path $projectRoot 'CHANGELOG.md'
$csprojPath    = Join-Path $projectRoot 'src\MiniCodex.App\MiniCodex.App.csproj'

New-Item -ItemType Directory -Path $patchDir  -Force | Out-Null
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
if (Test-Path $logPath) { Remove-Item -LiteralPath $logPath -Force }

function Log {
    param([string]$Message)
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Message"
    Write-Host $line
    [System.IO.File]::AppendAllText($logPath, "$line`r`n", (New-Object System.Text.UTF8Encoding($false)))
}

function Assert {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        Log "ASSERT FAILED: $Message"
        throw $Message
    }
}

function Replace-Exact {
    param([string]$Content, [string]$Old, [string]$New, [int]$ExpectedCount = 1)
    $cnt = [regex]::Matches($Content, [regex]::Escape($Old)).Count
    if ($cnt -ne $ExpectedCount) {
        throw "Replace-Exact: anchor count $cnt != expected $ExpectedCount (first 60: '$($Old.Substring(0,[Math]::Min(60,$Old.Length)))')"
    }
    return $Content.Replace($Old, $New)
}

Log "projectRoot = $projectRoot"
Log "target      = $csprojPath"

# STEP 1: Backup
Log "STEP 1: backup MiniCodex.App.csproj"
Copy-Item -LiteralPath $csprojPath -Destination (Join-Path $backupDir "MiniCodex.App.csproj.bak_$version") -Force
Log "  backed up"

# STEP 2: Pre-flight
Log "STEP 2: pre-flight checks"
$csproj = [System.IO.File]::ReadAllText($csprojPath)

$cntAnchor = [regex]::Matches($csproj, [regex]::Escape('<InformationalVersion>0.3.5</InformationalVersion>')).Count
Log "  gate1: InformationalVersion anchor count = $cntAnchor (must be 1)"
Assert ($cntAnchor -eq 1) "InformationalVersion anchor count=$cntAnchor - unexpected state"

$cntProp = [regex]::Matches($csproj, [regex]::Escape('<IncludeSourceRevisionInInformationalVersion>false</IncludeSourceRevisionInInformationalVersion>')).Count
Log "  gate2: IncludeSourceRevision property count = $cntProp (must be 0)"
Assert ($cntProp -eq 0) "Property already present - patch may already be applied"

# STEP 3: Insert property
Log "STEP 3: insert IncludeSourceRevisionInInformationalVersion=false"
$oldLine = '<InformationalVersion>0.3.5</InformationalVersion>'
$newLine = '<InformationalVersion>0.3.5</InformationalVersion>' + "`r`n" + '    <IncludeSourceRevisionInInformationalVersion>false</IncludeSourceRevisionInInformationalVersion>'

$csproj = Replace-Exact -Content $csproj -Old $oldLine -New $newLine -ExpectedCount 1
[System.IO.File]::WriteAllText($csprojPath, $csproj, (New-Object System.Text.UTF8Encoding($false)))
Log "  wrote $csprojPath"

# STEP 4: Build gatekeeper
Log "STEP 4: build gatekeeper (App.csproj, Debug)"
Push-Location $projectRoot
try {
    $buildOut = & dotnet build 'D:\AI\MiniCodex\src\MiniCodex.App\MiniCodex.App.csproj' -c Debug --nologo 2>&1
    $buildExit = $LASTEXITCODE
    foreach ($ln in $buildOut) {
        Write-Host $ln
        [System.IO.File]::AppendAllText($logPath, "$ln`r`n", (New-Object System.Text.UTF8Encoding($false)))
    }
} finally {
    Pop-Location
}
Assert ($buildExit -eq 0) "dotnet build failed (exit=$buildExit)"
Log "  build OK"

# STEP 5: Verify binary version
Log "STEP 5: verify built binary version (0.3.5, no sha)"
$builtDll = Join-Path $projectRoot 'src\MiniCodex.App\bin\Debug\net8.0\MiniCodex.dll'
Assert (Test-Path -LiteralPath $builtDll) "built DLL not found: $builtDll"
$vi = (Get-Item -LiteralPath $builtDll).VersionInfo
Log "  FileVersion    = $($vi.FileVersion)"
Log "  ProductVersion = $($vi.ProductVersion)"

# Should be exactly 0.3.5 now
Assert ($vi.ProductVersion -eq '0.3.5') "ProductVersion still has sha or wrong version: $($vi.ProductVersion)"
Log "  binary version clean (no sha)"

# STEP 6: CHANGELOG entry
Log "STEP 6: prepend CHANGELOG entry"
$marker = '<!-- patch 0.8.21-fix-about-version applied -->'
$entry = @'
## [Unreleased]

### Fixed
- AboutViewModel: removed +<sha> from version display by adding IncludeSourceRevisionInInformationalVersion=false.

'@ + $marker + "`r`n`r`n"

$changelog = [System.IO.File]::ReadAllText($changelogPath)
$clNew = $entry + $changelog
[System.IO.File]::WriteAllText($changelogPath, $clNew, (New-Object System.Text.UTF8Encoding($false)))
Log "  prepended CHANGELOG entry"

Log ""
Log "=== patch $version DONE ==="