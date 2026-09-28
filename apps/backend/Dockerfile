# Base image
FROM node:22.23.2-slim AS base
RUN apt-get update && apt-get install -y openssl && rm -rf /var/lib/apt/lists/*
ENV PNPM_HOME="/pnpm"
ENV PATH="$PNPM_HOME:$PATH"
RUN corepack enable

# Build stage
FROM base AS builder
WORKDIR /app

# Set dummy DATABASE_URL for Prisma
ENV DATABASE_URL="postgresql://dummy:dummy@localhost:5432/dummy?schema=public"

# Copy everything
COPY . .

# Install all dependencies
RUN pnpm install --frozen-lockfile

# Build shared package
RUN pnpm --filter @forumo/shared build

# Generate Prisma client and build backend
RUN pnpm --filter backend prisma:generate
RUN pnpm --filter backend build

# Production stage
FROM base AS runner
WORKDIR /app

# Create non-root user
RUN groupadd --gid 1001 nodejs && \
    useradd --uid 1001 --gid nodejs --shell /bin/bash --create-home appuser

# Copy built app and node_modules from builder
COPY --from=builder --chown=appuser:nodejs /app/apps/backend/dist ./apps/backend/dist
COPY --from=builder --chown=appuser:nodejs /app/packages/shared/dist ./packages/shared/dist
COPY --from=builder --chown=appuser:nodejs /app/packages/shared/package.json ./packages/shared/package.json
COPY --from=builder --chown=appuser:nodejs /app/packages/config/package.json ./packages/config/package.json
COPY --from=builder --chown=appuser:nodejs /app/apps/backend/prisma ./apps/backend/prisma
COPY --from=builder --chown=appuser:nodejs /app/package.json ./package.json
COPY --chown=appuser:nodejs apps/backend/entrypoint.sh ./apps/backend/entrypoint.sh
COPY --from=builder --chown=appuser:nodejs /app/node_modules ./node_modules
COPY --from=builder --chown=appuser:nodejs /app/packages ./packages

# Fix permissions for Prisma engines (needed for migrations)
RUN chown -R appuser:nodejs /app/node_modules/.pnpm/@prisma+engines* 2>/dev/null || true

# Create prisma symlink in .bin (not preserved when copying node_modules)
RUN ln -sf /app/node_modules/.pnpm/node_modules/.bin/prisma /app/node_modules/.bin/prisma

# Fix permissions for appuser to write to workspace root (needed for pnpm temp files)
RUN chown -R appuser:nodejs /app

ENV NODE_ENV=production
EXPOSE 4000

# Pin pnpm version to match packageManager in package.json
RUN corepack prepare pnpm@11.19.0 --activate

# Make entrypoint executable and switch to non-root user
RUN chmod +x /app/apps/backend/entrypoint.sh
USER appuser

ENTRYPOINT ["/app/apps/backend/entrypoint.sh"]
CMD ["pnpm", "start"]