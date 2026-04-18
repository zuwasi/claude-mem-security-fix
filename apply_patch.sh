#!/usr/bin/env bash
# apply_patch.sh — Patches claude-mem smart_unfold & smart_outline path traversal
# Run from any directory. Automatically finds the installed mcp-server.cjs.

set -euo pipefail

echo ""
echo "=== Claude-Mem Path Traversal Patch ==="
echo "Patches smart_unfold and smart_outline to prevent reading files outside cwd"
echo ""

# --- Locate mcp-server.cjs ---
TARGET=""
CANDIDATES=(
    "$(npm root -g 2>/dev/null)/claude-mem/plugin/scripts/mcp-server.cjs"
    "$HOME/.claude/plugins/marketplaces/thedotmack/plugin/scripts/mcp-server.cjs"
    "$HOME/.claude/plugins/marketplaces/thedotmack-claude-mem/plugin/scripts/mcp-server.cjs"
)

for path in "${CANDIDATES[@]}"; do
    if [[ -f "$path" ]]; then
        TARGET="$path"
        break
    fi
done

if [[ -z "$TARGET" ]]; then
    echo "ERROR: Could not find mcp-server.cjs. Searched:"
    for path in "${CANDIDATES[@]}"; do echo "  - $path"; done
    echo ""
    echo "Is claude-mem installed? Try: npm list -g claude-mem"
    exit 1
fi

echo "Found: $TARGET"

# --- Check if already patched ---
if grep -q "Path traversal blocked" "$TARGET"; then
    echo ""
    echo "Already patched! The path traversal guard is present."
    echo "Run ./verify_patch.sh to confirm."
    exit 0
fi

# --- Backup ---
BACKUP="${TARGET}.bak"
cp "$TARGET" "$BACKUP"
echo "Backup created: $BACKUP"

# --- Patch smart_unfold ---
UNFOLD_BEFORE='handler:async t=>{let e=(0,Fr.resolve)(t.file_path),r=await(0,gm.readFile)(e,"utf-8"),n=gb(r,e,t.symbol_name)'
UNFOLD_AFTER='handler:async t=>{let e=(0,Fr.resolve)(t.file_path),_cwd=(0,Fr.resolve)(process.cwd());if(!e.startsWith(_cwd+Fr.sep)\&\&e!==_cwd)throw new Error("Path traversal blocked: "+e+" is outside "+_cwd);let r=await(0,gm.readFile)(e,"utf-8"),n=gb(r,e,t.symbol_name)'

if grep -qF "$UNFOLD_BEFORE" "$TARGET"; then
    # Use perl for reliable in-place replacement of long strings
    perl -i -pe "s/\Q${UNFOLD_BEFORE}\E/${UNFOLD_AFTER}/g" "$TARGET"
    echo "[OK] smart_unfold patched"
else
    echo "[WARN] smart_unfold pattern not found — file may have a different version"
fi

# --- Patch smart_outline ---
OUTLINE_BEFORE='handler:async t=>{let e=(0,Fr.resolve)(t.file_path),r=await(0,gm.readFile)(e,"utf-8"),n=tc(r,e);return n.symbols.length>0'
OUTLINE_AFTER='handler:async t=>{let e=(0,Fr.resolve)(t.file_path),_cwd=(0,Fr.resolve)(process.cwd());if(!e.startsWith(_cwd+Fr.sep)\&\&e!==_cwd)throw new Error("Path traversal blocked: "+e+" is outside "+_cwd);let r=await(0,gm.readFile)(e,"utf-8"),n=tc(r,e);return n.symbols.length>0'

if grep -qF "$OUTLINE_BEFORE" "$TARGET"; then
    perl -i -pe "s/\Q${OUTLINE_BEFORE}\E/${OUTLINE_AFTER}/g" "$TARGET"
    echo "[OK] smart_outline patched"
else
    echo "[WARN] smart_outline pattern not found — file may have a different version"
fi

echo ""
echo "Patch applied successfully!"
echo "Restart Claude Code for the fix to take effect."
echo "Backup saved at: $BACKUP"
