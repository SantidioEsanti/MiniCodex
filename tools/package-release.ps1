$version = "0.3.0"
$outDir = "D:\AI\MiniCodex\Release_$version"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

# 1. Publish Binary
Write-Host "Building Release..."
dotnet publish src\MiniCodex.App\MiniCodex.App.csproj -c Release -r win-x64 --self-contained false -p:PublishSingleFile=true -o "$outDir\Binary"

# 2. Create Source Archive
Write-Host "Zipping Source..."
$sourceFiles = Get-ChildItem -Path "D:\AI\MiniCodex" -Exclude "backups", "Release_*", "data", "bin", "obj", ".git", "*.log"
Compress-Archive -Path $sourceFiles.FullName -DestinationPath "$outDir\MiniCodex_$version_source.zip" -Force

# 3. Create Binary Archive
Write-Host "Zipping Binary..."
Compress-Archive -Path "$outDir\Binary\*" -DestinationPath "$outDir\MiniCodex_$version_win-x64.zip" -Force

# 4. Cleanup temp binary folder
Remove-Item -Recurse -Force "$outDir\Binary"

Write-Host "Done! Archives are in $outDir"