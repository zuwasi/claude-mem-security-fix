# verify_patch.ps1 — Verifies the path traversal patch is applied

$ErrorActionPreference = "Stop"

Write-Host "`n=== Claude-Mem Patch Verification ===" -ForegroundColor Cyan

$candidates = @(
    "$env:APPDATA\npm\node_modules\claude-mem\plugin\scripts\mcp-server.cjs",
    "$env:USERPROFILE\.claude\plugins\marketplaces\thedotmack\plugin\scripts\mcp-server.cjs",
    "$env:USERPROFILE\.claude\plugins\marketplaces\thedotmack-claude-mem\plugin\scripts\mcp-server.cjs"
)

$targetFile = $null
foreach ($path in $candidates) {
    if (Test-Path $path) {
        $targetFile = $path
        break
    }
}

if (-not $targetFile) {
    Write-Host "ERROR: claude-mem not found" -ForegroundColor Red
    exit 1
}

Write-Host "Checking: $targetFile`n" -ForegroundColor Gray

$matches = Select-String -Path $targetFile -Pattern "Path traversal blocked" -AllMatches
$count = ($matches | Measure-Object).Count

if ($count -eq 2) {
    Write-Host "[PASS] Both smart_unfold and smart_outline are patched ($count guards found)" -ForegroundColor Green
} elseif ($count -eq 1) {
    Write-Host "[PARTIAL] Only 1 of 2 handlers is patched — re-run apply_patch.ps1" -ForegroundColor Yellow
} else {
    Write-Host "[FAIL] No patch detected — run apply_patch.ps1 first" -ForegroundColor Red
}

# Check version
$pkg = Get-Content (Join-Path (Split-Path (Split-Path $targetFile)) "..\..\package.json") -Raw -ErrorAction SilentlyContinue | ConvertFrom-Json -ErrorAction SilentlyContinue
if ($pkg) {
    Write-Host "`nclaude-mem version: $($pkg.version)" -ForegroundColor Gray
}
