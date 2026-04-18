# Claude-Mem: Unauthenticated Local Memory API Exposure

## ⚠️ Security Advisory

This repository documents verified security vulnerabilities in [thedotmack/claude-mem](https://github.com/thedotmack/claude-mem) (v12.2.0 and earlier) and provides a **local patch** to mitigate the most critical finding — **path traversal in `smart_unfold` and `smart_outline` MCP tools**.

> **Overall Risk Rating: HIGH**

---

## Findings Summary

| # | Finding | Severity | Status |
|---|---------|----------|--------|
| 1 | Unauthenticated HTTP API on port 37777 | Medium | No token auth; admin endpoints have IP-only guard; default binds localhost |
| 2 | **Path traversal in `smart_unfold` / `smart_outline`** | **High** | **Unpatched upstream — fix provided here** |
| 3 | Process leaks / zombie accumulation | High | Substantially mitigated upstream (ProcessRegistry, reaper, hard cap) |
| 4 | Supply-chain / governance risk | High | Structural — single maintainer, pre-1.0 SDK dep, `curl \| bash` install, `2fa: false` |

---

## Finding 1: Unauthenticated HTTP API (Port 37777)

The worker daemon exposes an Express HTTP API on port 37777 with **no bearer token or API key**. Any local process can call any non-admin endpoint.

**Mitigating factors:**
- Default binding is `127.0.0.1` (not reachable from other machines)
- Admin endpoints (`/api/admin/restart`, `/api/admin/shutdown`) have `requireLocalhost` IP checks
- CORS restricts browser origins to `localhost` / `127.0.0.1`

**Still exposed:**
- CORS does **not** block `curl`, scripts, or local malware
- Any local process can read/write all memory data without authentication
- Users who set `CLAUDE_MEM_WORKER_HOST=0.0.0.0` (e.g., for Docker) are fully exposed

---

## Finding 2: Path Traversal in `smart_unfold` / `smart_outline` (CRITICAL)

### The Vulnerability

Both MCP tool handlers resolve `file_path` with a bare `resolve()` call and then `readFile()` the result **with zero containment checks**:

```javascript
// smart_unfold handler (vulnerable)
handler: async (args) => {
  const filePath = resolve(args.file_path);       // ← normalizes but does NOT restrict
  const content = await readFile(filePath, 'utf-8'); // ← reads ANY file on disk
  // ...
}
```

**Exploitation:** Any MCP client (or a prompt-injected Claude session) can call:
```
smart_unfold(file_path="/etc/passwd", symbol_name="x")
// or on Windows:
smart_unfold(file_path="C:\\Users\\victim\\.ssh\\id_rsa", symbol_name="x")
```
The file contents are returned in the response (either directly or via the "Symbol not found, available symbols: ..." error path).

### The Fix Already Exists (in CorpusStore)

The project's own `CorpusStore.getFilePath()` has proper two-layer defense:

```javascript
// CorpusStore — PROPERLY GUARDED
private validateCorpusName(name: string): string {
  if (!/^[a-zA-Z0-9._-]+$/.test(trimmed)) {     // allowlist regex
    throw new Error('Invalid corpus name');
  }
  return trimmed;
}

private getFilePath(name: string): string {
  const safeName = this.validateCorpusName(name);
  const resolved = path.resolve(this.corporaDir, `${safeName}.corpus.json`);
  if (!resolved.startsWith(path.resolve(this.corporaDir) + path.sep)) {  // containment check
    throw new Error('Invalid corpus name');
  }
  return resolved;
}
```

This pattern was **never applied** to `smart_unfold` or `smart_outline`.

---

## Finding 3: Process Leaks / Zombie Accumulation

This was a confirmed bug (Issue #737 — user reported 155 processes, 51 GB RAM). It has been **substantially mitigated** with:

- `ProcessRegistry` with PID capture
- Orphan reaper (every 30 seconds)
- Stale session reaper (every 2 minutes)
- Hard cap of 10 processes with SIGKILL escalation
- Process Supervisor for unified lifecycle

**Remaining risk:** The mitigations rely on `ps` output parsing which is fragile across platforms.

---

## Finding 4: Supply-Chain / Governance Risk

| Risk | Evidence |
|------|----------|
| Single maintainer | All commits from one author (`thedotmack`) |
| Pre-1.0 SDK dependency | `@anthropic-ai/claude-agent-sdk ^0.1.76` |
| `trustedDependencies` | 10 packages with `postinstall` execution allowed |
| `curl \| bash` install | Install script fetched from `install.cmem.ai` |
| No 2FA on npm | `2fa: false` in publish config |
| No SBOM | No `sbom.json` or CycloneDX artifact |
| AI-modified code incident | Documented in v12.1.4 CHANGELOG |

---

## Upstream Pull Request

ESL has submitted a pull request to fix this upstream:
**[fix: add path traversal prevention to smart_unfold and smart_outline (CWE-22)](https://github.com/thedotmack/claude-mem/pulls?q=is%3Apr+author%3Azuwasi)** → `thedotmack/claude-mem`

Until the PR is merged, apply the local patch below.

## How to Apply the Fix

See **[APPLY_FIX.md](APPLY_FIX.md)** for step-by-step instructions and the patch script.

### Quick Version (PowerShell)

```powershell
# Run the automated patch script
.\apply_patch.ps1
```

### Quick Version (Manual)

See the `patch/` directory for the diff file, or read `APPLY_FIX.md` for manual instructions.

---

## Files in This Repository

| File | Description |
|------|-------------|
| `README.md` | This document — full vulnerability report |
| `APPLY_FIX.md` | Step-by-step patching instructions for Windows and Unix |
| `apply_patch.ps1` | Automated PowerShell patch script |
| `apply_patch.sh` | Automated Bash patch script (macOS/Linux) |
| `patch/smart_unfold_outline_path_traversal.diff` | Conceptual diff showing the fix |
| `verify_patch.ps1` | Verification script (Windows) |
| `verify_patch.sh` | Verification script (macOS/Linux) |

---

## Disclaimer

This repository is published for **defensive purposes** — to help teams using `claude-mem` protect themselves until an upstream fix is released. No exploit code is provided. The findings were independently verified against the source code of claude-mem v12.2.0.

---

## License

MIT — use freely to protect your systems.
