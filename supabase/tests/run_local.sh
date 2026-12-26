#!/usr/bin/env bash
# Runs tests/rls_test.sql against the running local Supabase stack
# (`npx supabase start`) inside a transaction that is rolled back.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .temp
C=$(docker ps --format '{{.Names}}' | grep -E '^supabase_db' | head -1)
[ -n "$C" ] || { echo "Local Supabase is not running (npx supabase start)"; exit 1; }
(echo "begin;"; grep -v '^\\set' tests/rls_test.sql; echo "rollback;") > .temp/rls_real.sql
docker cp .temp/rls_real.sql "$C":/tmp/rls_real.sql
docker exec "$C" sh -c 'psql -U postgres -v ON_ERROR_STOP=1 -q -f /tmp/rls_real.sql > /tmp/rls_out.txt 2>&1; echo exit=$? >> /tmp/rls_out.txt'
docker cp "$C":/tmp/rls_out.txt .temp/rls_real_out.txt
grep -E "NOTICE|ERROR|FAIL|PASSED" .temp/rls_real_out.txt | sed 's/^psql:[^ ]* //'
grep -q "ALL RLS TESTS PASSED" .temp/rls_real_out.txt
