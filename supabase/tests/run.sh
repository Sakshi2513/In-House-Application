#!/usr/bin/env bash
# Builds the database in a throwaway container, runs the rule tests, then removes the container.
cd "$(dirname "$0")/.." || exit 1
export MSYS_NO_PATHCONV=1
C=pune_schema_test
docker info >/dev/null 2>&1 || { echo "Docker is not running. Run: docker desktop start"; exit 1; }
docker rm -f -v $C >/dev/null 2>&1
docker run -d --name $C --network none -e POSTGRES_PASSWORD=test postgis/postgis:17-3.5 >/dev/null || exit 1
trap 'docker rm -f -v $C >/dev/null' EXIT
# the image restarts once while setting up; it listens on 127.0.0.1 only when ready
for i in $(seq 1 60); do docker exec $C pg_isready -q -h 127.0.0.1 && break; sleep 1; done
docker exec $C createdb -U postgres -T template0 pune || exit 1
docker exec $C psql -U postgres -q -c "alter database pune set search_path = public, extensions"
sql() { docker exec -i $C psql -U postgres -d pune -q -v ON_ERROR_STOP=1 "$@"; }
for f in tests/local_stub.sql migrations/*.sql; do
  out=$(sql < "$f" 2>&1) || { echo "FAILED in $f"; echo "$out"; exit 1; }
done
echo "database built"
sql < tests/rules_test.sql 2>&1 | grep -v NOTICE
[ "${PIPESTATUS[0]}" = 0 ] || { echo "TEST STOPPED WITH AN ERROR"; exit 1; }
sql < tests/access_test.sql 2>&1 | grep -v NOTICE
[ "${PIPESTATUS[0]}" = 0 ] || { echo "TEST STOPPED WITH AN ERROR"; exit 1; }
echo "== two people at the same moment"
bash tests/same_time_test.sh
