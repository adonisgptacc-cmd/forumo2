# Forumo Prod-Readiness Design

**Date:** 2026-09-24
**Goal:** Bring Forumo (backend + web + admin + mobile + moderation-service + shared contracts + infra) to a reproducible, prod-ready working app.
**Method:** Infra-first sequential remediation. TDD throughout. No dev servers started by agents.
**Source evidence:** Repo-wide read-only scans 2026-09-24 (backend / web+admin / mobile+shared / infra+governance). No files changed during diagnosis.

## 1. Agreed scope (clarified)

- **Finish line:** Prod-ready all apps (not just local dev, not just staging).
- **Protected changes:** Included with per-phase owner approval — escrow/auction state machines, payouts/payment webhooks, Prisma schema/migrations, prod deploys/rollbacks, secrets/credentials, production data.
- **Depth:** Full hardening for mobile + admin (not parity-minimal, not deferred).
- **Sequencing:** Infra-first (chosen over contract-first and vertical-slice).

## 2. Starting state (facts)

- Monorepo: `apps/backend` (NestJS 10, 25 feature modules + `app.module.ts`), `apps/web` + `apps/admin` (Next.js 15), `apps/mobile` (Expo 50, 27 screens), `apps/moderation-service` (FastAPI), `packages/shared` (Zod + ForumoApiClient), `packages/design-system` (4 components), `packages/config`.
- Git: `main...origin/main [ahead 23]`, 6 dirty files (`.dockerignore`, `apps/backend/Dockerfile`, `apps/backend/entrypoint.sh`, `apps/backend/tsconfig.build.json`, `apps/web/Dockerfile`, `packages/shared/package.json`).
- Blockers: `packages/shared` points to `dist/` which does not exist and `tsc` emits declarations only; lockfile out of sync (shared added `typescript` + `build` with no lock update); backend Dockerfile uses `--no-frozen-lockfile` while CI/web use `--frozen-lockfile`; backend entrypoint hardcodes `prisma@5.22.0`; local Node `v25.1.0` vs pinned `22.23.2`; local `.env` ~12 keys vs ~60+ in `.env.example`; admin has k8s manifests but no Dockerfile/compose/CI build.
- Backend gaps: missing specs in `analytics/`, `cart/`, `fees/`, `shipping/`; missing Swagger on cart/shipping/analytics/orders/payments/shippo-webhook; Stripe non-prod webhook fails open (`payments.service.ts:27-61`); `console.log([MagicLink] email+link)` PII in `auth.service.ts:181,184`; `Offer.status` is String not enum; `Collection.productIds` is String[] not FK.
- Shared drift: no `escrow` or `kyc` namespaces; `payouts.requestPayout` has no backend route; backend payout onboard/callback/admin/schedule + paystack banks have no shared methods; shipping only `getRates`; disputes admin-only; mobile uses raw `apiClient.get/post("/kyc/*")`, `orders.updateStatus DISPUTED`, `GET /orders/seller/analytics` with local interfaces.
- Web/admin: `MockApiClient` generics return `{} as any` (`apps/web/src/lib/api-client.ts:326-349`); web has 11 `error.tsx` but 0 `loading.tsx`; admin has 0 `error/loading/not-found.tsx`, 0 design-system imports, no `/categories`, `/fees`, `/admin` overview.
- Mobile: 27 screens wired, 0 `src` tests, 0 React Query, local `cartStore` bypasses `api.cart`, 8 screens lack deep links.
- Moderation: auth exists (`X-Internal-Token`, fail-closed) but docs say "no auth"; Dockerfile unpinned Python, no non-root, no HEALTHCHECK; no CI pytest; in-memory metrics; keyword rotation needs restart.
- Governance: `.assistant/decisions/` only `0001`, `learnings.md` empty, `project-context.md` gaps stale (2026-05-29).

## 3. Architecture (phase order)

```
0 Stabilize -> 1 Shared/Infra -> 2 Backend -> 3 Web/Admin -> 4 Mobile -> 5 Moderation/Obs -> 6 Staging/Prod
```

Each phase ends with independently testable, committable software. Later phases consume only interfaces produced by earlier phases. No phase starts dev servers. Protected changes gate at phase entry with scoped owner approval.

## 4. Components (what each phase owns)

### Phase 0 — Stabilize + baseline
- Pin toolchain to Node `22.23.2`, pnpm `11.19.0` (`.node-version`, `engines`, Docker base, CI assert stay aligned).
- Decide disposition of 6 dirty files + 23 unpushed commits (commit/stash/split, push to review branch, no direct prod push).
- Run `pnpm install` clean, record baseline `verify:quick` + `test:hygiene` + `test:ai-config` + `test:deployment` + `test:dependency-security` results as TDD red baseline.

### Phase 1 — Shared contracts + container build
- `packages/shared`: emit both JS + DTS to `dist/` (fix `tsconfig.json` emit, keep `src` alias for dev via `tsconfig.base.json` + babel + `transpilePackages`), update `pnpm-lock.yaml`, restore deterministic `pnpm install --frozen-lockfile` everywhere.
- Backend Dockerfile: reproducible multi-stage copy, remove `--no-frozen-lockfile`, unpin Prisma path (resolve version dynamically), fix `CMD`/entrypoint `cd` coupling, add trailing newlines.
- Web Dockerfile: restore shared build via turbo `^build` ordering (not ad-hoc filter chain).
- `.dockerignore` dedupe + newline. `tsconfig.build.json` `skipLibCheck` decision recorded (keep or remove with reason).

### Phase 2 — Backend correctness
- Swagger: add `@ApiTags/BearerAuth/Operation/Response` to cart, shipping, analytics, orders, payments, shippo-webhook controllers; keep `{data,meta,error}` envelope via `AllExceptionsFilter`.
- Webhooks fail-closed everywhere: fix Stripe non-prod open path to verify-or-reject like Paystack/Shippo; keep raw-body + `timingSafeEqual` + HMAC checks.
- Remove MagicLink PII logs, replace spec `console.debug` with test reporters, keep Pino structured logging without credentials/tokens/KYC/PMs.
- Add specs for `analytics/cart/fees/shipping` to meet 80% changed-behavior coverage; keep Jest thresholds (branches 23 / functions 38 / lines 44) green or raise with reason.
- Schema decisions (each needs migration approval): `Offer.status` String->enum, `Collection.productIds` String[]->FK/join, `WebhookEvent/OutboxEvent` ownership, `FeeSchedule` wiring. If deferred, record why in `.assistant/decisions/`.

### Phase 3 — Web + Admin parity
- Fix or remove `MockApiClient` generic stubs; enforce `NEXT_PUBLIC_USE_API_MOCKS` never in prod builds.
- Add missing `loading.tsx` (web) and `error/loading/not-found.tsx` (admin); keep local `ErrorState` where it adds value but align with App Router conventions.
- Admin: add `Dockerfile` + compose + CI build for `:3001`, fix `basePath`/probes to match k8s, decide `/categories`, `/fees`, `/admin` overview (build or explicitly defer with decision record).
- Design-system: adopt `Button/Card/DataTable/FilterBar` where fitting or record explicit divergence (dark-slate scheme, generic props) so future work does not churn.
- Keep `ForumoApiClient` as sole transport; document the 4 auth-edge direct `fetch()` exceptions with reason.

### Phase 4 — Mobile hardening
- Add TanStack Query + `hooks.ts`/`query-keys.ts` parity with web; migrate 27 screens off direct `useAuth().apiClient` in effects to query/mutation hooks.
- Cart parity via `api.cart` (remove local-only bypass or record offline-first reason); escrow/KYC/payouts/shipping via new typed shared methods (Phase 1-2 interfaces), remove local interfaces.
- Deep links for Cart, Checkout, Offers, CreateListing, MyListings, EditListing, SellerDashboard, KYC.
- Add `src` unit/integration tests to 80% changed coverage + keep existing Detox/critical-path E2E green.

### Phase 5 — Moderation + observability
- Pin `python:3.11-slim` digest/minor, add non-root user + `HEALTHCHECK`, change compose `depends_on` to `service_healthy`.
- Add CI `pytest` (`tests/test_auth.py` + new coverage), export Prometheus metrics (replace in-memory), allow keyword/token rotation without restart.
- Fix docs: moderation-service `CLAUDE.md` auth section + `project-context.md` token contract + backend env table (`MODERATION_INTERNAL_TOKEN`, `SHIPPO_*`, `STRIPE_CONNECT_*`, `ESCROW_AUTO_RELEASE_DAYS`, `APP_URL` vs `FRONTEND_URL`).

### Phase 6 — Staging to prod
- `docker-compose.test.yml` (drop obsolete `version`, fix minio volume), staging compose + K8s probes (`/api/v1/health/live`, `/ready`, keep `healthz` alias only if needed), External Secrets (`forumo-backend/web/admin-secrets`), Vercel preview rules.
- E2E: web build with `USE_API_MOCKS=true` only in E2E; staging uses real secrets; keep Detox paused-gate explicit.
- Gates green: `verify:quick`, `test:*`, `build`, Trivy fs, gitleaks, `pnpm audit`, `deployment-config` + `smoke` + `prisma-drift` checks. Update runbooks + `.assistant/decisions/` + `learnings.md`.

## 5. Data flow
Prisma schema = persistence truth; Zod (`nestjs-zod`, `packages/shared`) = runtime truth. Backend `PrismaService` singleton only (no ad-hoc clients; type-only `@prisma/client` imports allowed but surfaced in review). Frontends/mobile consume `ForumoApiClient` + shared Zod types; no duplicated transport. Webhook ingress verifies signature before any business logic. Escrow/auction transitions remain in their modules; Phase 2 does not restructure state machines without separate approval.

## 6. Error handling + security
Fail-closed webhooks, `401` on missing/invalid signatures, `503` if moderation token unset. Standard envelope everywhere. Pino only, no PII/secrets in logs. Role checks server-side (`@Roles` + `RolesGuard`, `assertAccountActive` in `JwtStrategy`), never UI-only. No raw card data in backend. Rate limits/CSRF/encoding/parameterized access at boundaries preserved.

## 7. Testing + Definition of Done
TDD per AGENTS.md: failing test -> smallest fix -> refactor green. Target 80% coverage on changed behavior where measurable. Per-phase gates: `format:check`, `lint`, `typecheck`, relevant `jest/vitest/node:test`, `build`. No dev/preview servers started by agents. Before handoff: final diff inspected, exact verified/not-verified reported, risks/rollback noted, durable decisions recorded without secrets. Protected changes cite scoped owner approval.

## 8. Risks
Large unpushed batch + dirty tree complicates bisect; lockfile/dist fix may surface hidden type errors; enum/FK migrations are destructive without backfill plan; mobile React Query migration touches all screens; admin image + K8s wiring may expose port/basePath drift.
