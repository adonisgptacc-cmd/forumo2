# Phase 0 Stabilize + Baseline Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Pin the toolchain and record a reproducible baseline so Phase 1+ has no hidden drift.

**Architecture:** Read-only triage first (git + toolchain + install + fast checks), then write one baseline report doc. No container rebuilds, no schema changes, no pushes.

**Tech Stack:** Node 22.23.2, pnpm 11.19.0, Turbo 2.x, Git, PowerShell 7+ (pwsh).

**Spec:** `docs/superpowers/specs/2026-09-24-forumo-prod-readiness-design.md` (Phase 0 section)

## Global Constraints

- Node `22.23.2` per `.node-version`, `.nvmrc`, `package.json:engines`, `apps/backend/Dockerfile:2`, `apps/web/Dockerfile:2`.
- pnpm `11.19.0` per `package.json:packageManager`.
- Do NOT start dev servers, preview servers, watchers, or long-running processes.
- Do NOT push, publish, merge, deploy, or mutate credentials (read-only git inspection + local commits only).
- Do NOT touch protected paths in this phase: escrow/auction logic, payouts/webhooks, Prisma schema/migrations, prod deploys/secrets.
- Record exact command output; report verified vs not-verified at handoff.

---

### Task 1: Pin + verify toolchain

**Files:**
- Read: `.node-version:1`, `.nvmrc:1`, `package.json:5-8`
- Test: none (verification only)

**Interfaces:**
- Consumes: installed Node/pnpm on PATH.
- Produces: `NODE_BASELINE`, `PNPM_BASELINE` strings for Task 4 report (e.g. `v22.23.2`, `11.19.0`).

- [ ] **Step 1: Switch to pinned Node and show versions**

```powershell
nvm use 22.23.2
node --version
pnpm --version
```

- [ ] **Step 2: Run versions and confirm exact match**

Run: `node --version; pnpm --version`
Expected: `v22.23.2` on first line and `11.19.0` on second line. If Node is still `v25.1.0`, STOP — record actual output, do not proceed to install tasks, report toolchain blocker.

- [ ] **Step 3: Record versions for baseline report**

Run: `node --version > $env:TEMP\forumo-node.txt; pnpm --version > $env:TEMP\forumo-pnpm.txt; Get-Content $env:TEMP\forumo-node.txt; Get-Content $env:TEMP\forumo-pnpm.txt`
Expected: PASS with the two pinned strings printed. Save these strings for Task 4.

### Task 2: Triage git dirty + ahead (read-only)

**Files:**
- Read: `git status`, `git diff --stat`, `git log --oneline -15` output only.

**Interfaces:**
- Consumes: repo at `C:\Users\ABADO\Desktop\forumo2` on branch `main`.
- Produces: `GIT_BASELINE` (ahead count, 6 dirty paths, top 15 SHAs) for Task 4.

- [ ] **Step 1: Capture branch + short status**

```powershell
git status --short --branch
```

- [ ] **Step 2: Run status and verify known dirty set**

Run: `git status --short --branch`
Expected: PASS with header `## main...origin/main [ahead 23]` (count may shift by ±2 if owner fetched; record actual number) and exactly these modified paths:

```text
M .dockerignore
M apps/backend/Dockerfile
M apps/backend/entrypoint.sh
M apps/backend/tsconfig.build.json
M apps/web/Dockerfile
M packages/shared/package.json
```

If extra `M`/`??` lines appear, record them verbatim — do not stage, do not stash, do not checkout.

- [ ] **Step 3: Capture diff stat + recent log**

```powershell
git diff --stat
git log --oneline -15
```

- [ ] **Step 4: Verify log head**

Run: `git log --oneline -5`
Expected: PASS with head `72244b5 security: bump next to 15.5.25 to fix critical RCE (GHSA-p293-qw3h-jr36)` (or a newer SHA if owner committed since 2026-09-24 — record actual head). No commits are created in this task.

### Task 3: Clean install status (no mutations beyond node_modules)

**Files:**
- Read: `package.json:9-46`, `pnpm-workspace.yaml:1-23`, `packages/shared/package.json:1-30`
- Test: install output only.

**Interfaces:**
- Consumes: `NODE_BASELINE=22.23.2` from Task 1.
- Produces: `INSTALL_BASELINE` (pass with warning vs fail) for Task 4.

- [ ] **Step 1: Run install and capture lockfile warning**

```powershell
pnpm install 2>&1 | Tee-Object -FilePath $env:TEMP\forumo-install.txt | Select-Object -First 40
```

- [ ] **Step 2: Verify expected out-of-sync signal**

Run: `Select-String -LiteralPath $env:TEMP\forumo-install.txt -Pattern "out of sync|frozen-lockfile|packages/shared" | Select-Object -First 10`
Expected: PASS with at least one line containing `out of sync with your lockfile` and `packages/shared` (known Phase 1 fix). This is the TDD red baseline — record it, do not run `pnpm install --no-frozen-lockfile`, do not update the lockfile in this phase.

### Task 4: Baseline fast checks (node:test only, no builds)

**Files:**
- Read: `tests/repository-hygiene.test.mjs`, `tests/ai-governance.test.mjs`, `tests/deployment-config.test.mjs`, `tests/dependency-security.test.mjs`
- Test: same four files.

**Interfaces:**
- Consumes: `NODE_BASELINE`, `GIT_BASELINE`, `INSTALL_BASELINE` from Tasks 1-3.
- Produces: `docs/superpowers/plans/2026-09-24-phase0-baseline-report.md` (created in Task 5).

- [ ] **Step 1: Run hygiene + governance checks**

```powershell
pnpm test:hygiene 2>&1 | Select-Object -First 30
pnpm test:ai-config 2>&1 | Select-Object -First 30
```

- [ ] **Step 2: Verify fast checks pass**

Run: `pnpm test:hygiene 2>&1 | Select-String -Pattern "pass [0-9]+|fail [0-9]+" | Select-Object -First 5`
Expected: PASS with `pass 4` / `fail 0` for hygiene and `pass 5` / `fail 0` for governance (counts from 2026-09-24 scan; record actual counts if they shifted).

- [ ] **Step 3: Run deployment + dependency-security checks (record only)**

```powershell
pnpm test:deployment 2>&1 | Select-Object -First 40
pnpm test:dependency-security 2>&1 | Select-Object -First 40
```

Expected: RECORD output verbatim (pass or fail both acceptable in Phase 0). Do not fix failures here — they become Phase 1+ tasks. Do not run `pnpm verify`, `pnpm typecheck`, `pnpm lint`, `pnpm test`, or `pnpm build` in Phase 0 (heavy; scheduled for Phase 1 baseline-after-fix).

### Task 5: Write baseline report + commit docs only

**Files:**
- Create: `docs/superpowers/plans/2026-09-24-phase0-baseline-report.md`
- Modify: none.
- Test: `tests/repository-hygiene.test.mjs`, `tests/ai-governance.test.mjs` (re-run if report claims pass).

**Interfaces:**
- Consumes: `NODE_BASELINE`, `GIT_BASELINE`, `INSTALL_BASELINE`, fast-check outputs from Tasks 1-4.
- Produces: committed baseline report; Phase 1 entry gate (toolchain pinned, drift inventoried).

- [ ] **Step 1: Write the failing assertion first (red)**

Create file `docs/superpowers/plans/2026-09-24-phase0-baseline-report.md` with this exact skeleton (fill X with Task 1-4 actuals, keep `TBD` nowhere):

```markdown
# Phase 0 Baseline Report (2026-09-24)

- Node: X (expected v22.23.2)
- pnpm: X (expected 11.19.0)
- Git: main...origin/main [ahead X], dirty: .dockerignore, apps/backend/Dockerfile, apps/backend/entrypoint.sh, apps/backend/tsconfig.build.json, apps/web/Dockerfile, packages/shared/package.json
- Install: X (expected: out-of-sync warning on packages/shared)
- test:hygiene: X/Y pass
- test:ai-config: X/Y pass
- test:deployment: <verbatim tail>
- test:dependency-security: <verbatim tail>
- Heavy gates NOT RUN: verify, typecheck, lint, test, build (deferred to Phase 1)
```

- [ ] **Step 2: Fill X from Task outputs and verify no placeholders**

Run: `Select-String -LiteralPath docs/superpowers/plans/2026-09-24-phase0-baseline-report.md -Pattern "TBD|TODO|XXX|appropriate|similar to" | Select-Object -First 5`
Expected: FAIL (no matches) — empty output means PASS. If any match, replace with actual values before continuing.

- [ ] **Step 3: Re-run fast checks to verify report claims**

Run: `pnpm test:hygiene 2>&1 | Select-Object -Last 12; pnpm test:ai-config 2>&1 | Select-Object -Last 12`
Expected: PASS with counts matching the report. If mismatch, fix the report (not the tests).

- [ ] **Step 4: Commit docs only**

```powershell
git add docs/superpowers/specs/2026-09-24-forumo-prod-readiness-design.md docs/superpowers/plans/2026-09-24-forumo-phase0-stabilize.md docs/superpowers/plans/2026-09-24-phase0-baseline-report.md
git commit -m "docs: add prod-readiness spec + phase0 stabilize plan and baseline"
```

Expected: PASS with 3 files committed, zero code/config changes. Do NOT push. If commit hooks reject, fix the docs issue and commit once more; do not amend a rejected commit, do not skip hooks.
