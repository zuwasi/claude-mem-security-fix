# How to Apply the Path Traversal Fix

This guide patches `smart_unfold` and `smart_outline` in claude-mem to prevent reading files outside the current working directory.

---

## Option 1: Automated Script (Recommended)

### Windows (PowerShell)

```powershell
git clone https://github.com/zuwasi/claude-mem-security-fix.git
cd claude-mem-security-fix
.\apply_patch.ps1
```

### macOS / Linux (Bash)

```bash
git clone https://github.com/zuwasi/claude-mem-security-fix.git
cd claude-mem-security-fix
chmod +x apply_patch.sh
./apply_patch.sh
```

---

## Option 2: Manual Patch

### Step 1: Locate your `mcp-server.cjs`

**Global npm install:**
```
# Windows
%APPDATA%\npm\node_modules\claude-mem\plugin\scripts\mcp-server.cjs

# macOS/Linux
$(npm root -g)/claude-mem/plugin/scripts/mcp-server.cjs
```

**Plugin install (Claude Code marketplace):**
```
# Windows
%USERPROFILE%\.claude\plugins\marketplaces\thedotmack\plugin\scripts\mcp-server.cjs

# macOS/Linux
~/.claude/plugins/marketplaces/thedotmack/plugin/scripts/mcp-server.cjs
```

### Step 2: Find and patch `smart_unfold`

Search for this exact string in the file:
```
handler:async t=>{let e=(0,Fr.resolve)(t.file_path),r=await(0,gm.readFile)(e,"utf-8"),n=gb(r,e,t.symbol_name)
```

Replace it with:
```
handler:async t=>{let e=(0,Fr.resolve)(t.file_path),_cwd=(0,Fr.resolve)(process.cwd());if(!e.startsWith(_cwd+Fr.sep)&&e!==_cwd)throw new Error("Path traversal blocked: "+e+" is outside "+_cwd);let r=await(0,gm.readFile)(e,"utf-8"),n=gb(r,e,t.symbol_name)
```

### Step 3: Find and patch `smart_outline`

Search for this exact string:
```
handler:async t=>{let e=(0,Fr.resolve)(t.file_path),r=await(0,gm.readFile)(e,"utf-8"),n=tc(r,e);return n.symbols.length>0
```

Replace it with:
```
handler:async t=>{let e=(0,Fr.resolve)(t.file_path),_cwd=(0,Fr.resolve)(process.cwd());if(!e.startsWith(_cwd+Fr.sep)&&e!==_cwd)throw new Error("Path traversal blocked: "+e+" is outside "+_cwd);let r=await(0,gm.readFile)(e,"utf-8"),n=tc(r,e);return n.symbols.length>0
```

### Step 4: Restart Claude Code

The MCP server loads on startup. You must restart Claude Code for the patch to take effect.

---

## What the Patch Does

The patch adds a **path containment check** after `resolve()` and before `readFile()`:

```javascript
// Pseudocode of the injected guard
const filePath = resolve(args.file_path);
const cwd = resolve(process.cwd());

if (!filePath.startsWith(cwd + path.sep) && filePath !== cwd) {
  throw new Error("Path traversal blocked: " + filePath + " is outside " + cwd);
}

// Only after passing the check:
const content = await readFile(filePath, 'utf-8');
```

This ensures that `smart_unfold` and `smart_outline` can only read files within the current project directory — the same directory Claude Code is operating in.

---

## ⚠️ Important Notes

1. **This patch is overwritten on updates.** Running `npm update -g claude-mem` or updating the plugin will replace `mcp-server.cjs`. Re-run the patch script after updating.

2. **`smart_search` is not patched** because it already scopes its recursive directory walk to the path you provide — it doesn't do arbitrary `readFile()` calls.

3. **This does not fix the unauthenticated HTTP API** (Finding 1). For that, consider adding a Windows Firewall rule:
   ```powershell
   New-NetFirewallRule -DisplayName "Block claude-mem 37777" -Direction Inbound -LocalPort 37777 -Protocol TCP -Action Block
   ```

---

## Verify the Patch

### Windows
```powershell
.\verify_patch.ps1
```

### macOS / Linux
```bash
./verify_patch.sh
```

Or manually check:
```powershell
Select-String "Path traversal blocked" "$env:APPDATA\npm\node_modules\claude-mem\plugin\scripts\mcp-server.cjs"
```

You should see **2 matches** — one for `smart_unfold`, one for `smart_outline`.
