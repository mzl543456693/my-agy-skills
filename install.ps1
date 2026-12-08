# Install all default Antigravity skills and plugins on Windows
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$TargetSkills = Join-Path $env:USERPROFILE ".gemini\config\skills"
$TargetPlugins = Join-Path $env:USERPROFILE ".gemini\config\plugins"

New-Item -ItemType Directory -Force -Path $TargetSkills | Out-Null
New-Item -ItemType Directory -Force -Path $TargetPlugins | Out-Null

$SrcSkills = Join-Path $RepoRoot "skills"
if (Test-Path $SrcSkills) {
    Get-ChildItem -Path $SrcSkills -Directory | ForEach-Object {
        Copy-Item -Recurse -Force $_.FullName $TargetSkills
        Write-Host "[OK] Installed skill: $($_.Name) -> $TargetSkills\$($_.Name)"
    }
}

$SrcPlugins = Join-Path $RepoRoot "plugins"
if (Test-Path $SrcPlugins) {
    Get-ChildItem -Path $SrcPlugins -Directory | ForEach-Object {
        Copy-Item -Recurse -Force $_.FullName $TargetPlugins
        Write-Host "[OK] Installed plugin: $($_.Name) -> $TargetPlugins\$($_.Name)"
    }
}

Write-Host "`nAll default skills and plugins installed successfully!"
