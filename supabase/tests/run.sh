#!/usr/bin/env bash
# Validates migrations + RLS on a throwaway Postgres 16 container.
# Usage: supabase/tests/run.sh   (requires Docker)
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .temp
C=uv-schema-test
docker rm -f $C >/dev/null 2>&1 || true
docker run -d --name $C -e POSTGRES_PASSWORD=test postgres:16 >/dev/null
for _ in $(seq 60); do docker exec $C pg_isready -U postgres -q 2>/dev/null && break; sleep 1; done
sleep 2
cat tests/supabase_stubs.sql migrations/*.sql > .temp/schema.sql
docker cp .temp/schema.sql $C:/tmp/schema.sql
docker cp tests/rls_test.sql $C:/tmp/rls_test.sql
# Snap-confined docker may drop stdout, so results go through a file.
docker exec $C sh -c 'psql -U postgres -v ON_ERROR_STOP=1 -q -f /tmp/schema.sql > /tmp/out.txt 2>&1 && psql -U postgres -v ON_ERROR_STOP=1 -q -f /tmp/rls_test.sql >> /tmp/out.txt 2>&1; echo "exit=$?" >> /tmp/out.txt'
docker cp $C:/tmp/out.txt .temp/test-output.txt
docker rm -f $C >/dev/null
cat .temp/test-output.txt
grep -q "ALL RLS TESTS PASSED" .temp/test-output.txt
