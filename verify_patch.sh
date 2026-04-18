#!/usr/bin/env bash
# verify_patch.sh — Verifies the path traversal patch is applied

set -euo pipefail

echo ""
echo "=== Claude-Mem Patch Verification ==="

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
    echo "ERROR: claude-mem not found"
    exit 1
fi

echo "Checking: $TARGET"
echo ""

COUNT=$(grep -c "Path traversal blocked" "$TARGET" || true)

if [[ "$COUNT" -eq 2 ]]; then
    echo "[PASS] Both smart_unfold and smart_outline are patched ($COUNT guards found)"
elif [[ "$COUNT" -eq 1 ]]; then
    echo "[PARTIAL] Only 1 of 2 handlers is patched — re-run ./apply_patch.sh"
else
    echo "[FAIL] No patch detected — run ./apply_patch.sh first"
fi
