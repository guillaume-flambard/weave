#!/usr/bin/env bash
# Checks run on each Renovate pull request by the Repair Renovate workflow (Node from the caller,
# Rust from the runner). Same as .github/workflows/ci.yml: cargo check and tests on Postgres with
# pgvector (started here in Docker), the web app's API error check and build. The Playwright e2e
# jobs are left out (browser, full stack).
set -euo pipefail
root=$PWD
pg=weave-check-pg-$$
docker run -d --rm --name "$pg" -p 5433:5432 \
  -e POSTGRES_USER=weave -e POSTGRES_PASSWORD=weave -e POSTGRES_DB=weave \
  pgvector/pgvector:pg16 >/dev/null
trap 'docker rm -f "$pg" >/dev/null 2>&1 || true' EXIT
for _ in $(seq 1 40); do
  docker exec "$pg" pg_isready -q -U weave -d weave && break
  sleep 3
done
docker exec "$pg" pg_isready -U weave -d weave
export DATABASE_URL=postgres://weave:weave@localhost:5433/weave
export TEST_DATABASE_URL=$DATABASE_URL
cargo check
cargo test

# pnpm at the version package.json pins (packageManager), through corepack, without a global install.
export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
shims=$(mktemp -d)
corepack enable --install-directory "$shims" pnpm
export PATH="$shims:$PATH"
cd "$root/apps/web"
pnpm install --frozen-lockfile
pnpm check:api-errors
pnpm build
