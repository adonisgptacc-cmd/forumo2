# Phase 0 Baseline Report (2026-09-24)

- Node: v25.1.0 (expected v22.23.2) — FAIL vs pinned toolchain. Task 1 BLOCKED: nvm unavailable on Windows host, could not switch to 22.23.2. Re-baseline under Node 22 required in Phase 1.
- pnpm: 11.19.0 (expected 11.19.0) — PASS.
- Git: main...origin/main [ahead 23], dirty: .dockerignore, apps/backend/Dockerfile, apps/backend/entrypoint.sh, apps/backend/tsconfig.build.json, apps/web/Dockerfile, packages/shared/package.json. Untracked: docs/superpowers/plans/2026-09-24-forumo-phase0-stabilize.md, docs/superpowers/specs/2026-09-24-forumo-prod-readiness-design.md. Head: 72244b5f8b1f0a172508bf617fdcc61fbb9628fe (72244b5 security: bump next to 15.5.25 to fix critical RCE).
- Install: DEFERRED (expected: out-of-sync warning on packages/shared) — Task 3 deferred until Node 22.23.2 provided. pnpm runs emitted lockfile-out-of-sync warning on packages/shared plus engine warning wanting node 22.23.2.
- test:hygiene: 4/4 pass, fail 0 — PASS.
- test:ai-config: 5/5 pass, fail 0 — PASS.
- test:deployment: 12/13 pass, fail 1 — FAIL (1): "✖ workspace installs generate the backend Prisma client explicitly (2.7997ms) / AssertionError: actual 'node ../../scripts/update-prisma-hash.mjs' vs expected 'prisma generate --schema prisma/schema.prisma' (tests/deployment-config.test.mjs:198:10)". No fix in Phase 0; Phase 1+ candidate.
- test:dependency-security: 3/3 pass, fail 0 — PASS.
- Heavy gates NOT RUN: verify, typecheck, lint, test, build (deferred to Phase 1)
