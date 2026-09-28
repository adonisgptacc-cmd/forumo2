#!/bin/sh
set -e

echo "Activating pinned pnpm version..."
corepack prepare pnpm@11.19.0 --activate

echo "Running migrations..."
cd /app/apps/backend && PRISMA_PKG=$(ls -d /app/node_modules/.pnpm/prisma@*/node_modules/prisma 2>/dev/null | head -n 1) && node "$PRISMA_PKG/build/index.js" migrate deploy --schema prisma/schema.prisma

echo "Starting application..."
exec pnpm start
