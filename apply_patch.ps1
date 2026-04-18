# apply_patch.ps1 — Patches claude-mem smart_unfold & smart_outline path traversal
# Run from any directory. Automatically finds the installed mcp-server.cjs.

$ErrorActionPreference = "Stop"

Write-Host "`n=== Claude-Mem Path Traversal Patch ===" -ForegroundColor Cyan
Write-Host "Patches smart_unfold and smart_outline to prevent reading files outside cwd`n"

# --- Locate mcp-server.cjs ---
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
    Write-Host "ERROR: Could not find mcp-server.cjs. Searched:" -ForegroundColor Red
    foreach ($path in $candidates) { Write-Host "  - $path" -ForegroundColor Yellow }
    Write-Host "`nIs claude-mem installed? Try: npm list -g claude-mem" -ForegroundColor Yellow
    exit 1
}

Write-Host "Found: $targetFile" -ForegroundColor Green

# --- Check if already patched ---
$content = Get-Content $targetFile -Raw
if ($content -match "Path traversal blocked") {
    Write-Host "`nAlready patched! The path traversal guard is present." -ForegroundColor Green
    Write-Host "Run verify_patch.ps1 to confirm." -ForegroundColor Cyan
    exit 0
}

# --- Backup ---
$backupFile = "$targetFile.bak"
Copy-Item $targetFile $backupFile -Force
Write-Host "Backup created: $backupFile" -ForegroundColor Gray

# --- Patch smart_unfold ---
$unfoldBefore = 'handler:async t=>{let e=(0,Fr.resolve)(t.file_path),r=await(0,gm.readFile)(e,"utf-8"),n=gb(r,e,t.symbol_name)'
$unfoldAfter  = 'handler:async t=>{let e=(0,Fr.resolve)(t.file_path),_cwd=(0,Fr.resolve)(process.cwd());if(!e.startsWith(_cwd+Fr.sep)&&e!==_cwd)throw new Error("Path traversal blocked: "+e+" is outside "+_cwd);let r=await(0,gm.readFile)(e,"utf-8"),n=gb(r,e,t.symbol_name)'

if ($content.Contains($unfoldBefore)) {
    $content = $content.Replace($unfoldBefore, $unfoldAfter)
    Write-Host "[OK] smart_unfold patched" -ForegroundColor Green
} else {
    Write-Host "[WARN] smart_unfold pattern not found — file may have a different version" -ForegroundColor Yellow
}

# --- Patch smart_outline ---
$outlineBefore = 'handler:async t=>{let e=(0,Fr.resolve)(t.file_path),r=await(0,gm.readFile)(e,"utf-8"),n=tc(r,e);return n.symbols.length>0'
$outlineAfter  = 'handler:async t=>{let e=(0,Fr.resolve)(t.file_path),_cwd=(0,Fr.resolve)(process.cwd());if(!e.startsWith(_cwd+Fr.sep)&&e!==_cwd)throw new Error("Path traversal blocked: "+e+" is outside "+_cwd);let r=await(0,gm.readFile)(e,"utf-8"),n=tc(r,e);return n.symbols.length>0'

if ($content.Contains($outlineBefore)) {
    $content = $content.Replace($outlineBefore, $outlineAfter)
    Write-Host "[OK] smart_outline patched" -ForegroundColor Green
} else {
    Write-Host "[WARN] smart_outline pattern not found — file may have a different version" -ForegroundColor Yellow
}

# --- Write patched file ---
Set-Content $targetFile -Value $content -NoNewline
Write-Host "`nPatch applied successfully!" -ForegroundColor Green
Write-Host "Restart Claude Code for the fix to take effect." -ForegroundColor Cyan
Write-Host "Backup saved at: $backupFile" -ForegroundColor Gray
