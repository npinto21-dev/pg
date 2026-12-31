#!/bin/sh
ROOT=$(cd "$(dirname "$0")/.." && pwd); P21C=${P21C:-p21c}
W=$(mktemp -d "${TMPDIR:-/tmp}/p21pg.XXXXXX"); NAME=p21pg-test-$$; PORT=${P21_PG_PORT:-25433}
BIN=${P21_PG_BIN:-/opt/homebrew/opt/postgresql@17/bin}
stop() {
    if [ -d "$W/data" ]; then "$BIN/pg_ctl" -D "$W/data" -m immediate stop >/dev/null 2>&1
    else podman rm -f $NAME >/dev/null 2>&1; fi
    rm -rf "$W"
}
trap stop EXIT
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$W/server.key" -out "$W/server.crt" -days 1 \
    -subj /CN=127.0.0.1 -addext subjectAltName=IP:127.0.0.1 2>/dev/null || exit 1
chmod 600 "$W/server.key"
if [ -x "$BIN/initdb" ]; then
    printf 's3gr3do@x' >"$W/pw"
    "$BIN/initdb" -D "$W/data" -U p21 --pwfile="$W/pw" -A scram-sha-256 -E UTF8 --locale=C --no-sync >"$W/init.log" 2>&1 || { cat "$W/init.log"; exit 1; }
    "$BIN/pg_ctl" -D "$W/data" -l "$W/log" -w -o "-p $PORT -h 127.0.0.1 -k '' -F -c ssl=on -c ssl_cert_file=$W/server.crt -c ssl_key_file=$W/server.key" start >/dev/null || { cat "$W/log"; exit 1; }
    sql() { PGPASSWORD='s3gr3do@x' "$BIN/psql" -h 127.0.0.1 -p "$PORT" -U p21 -d postgres -qtAc "$1"; }
else
    command -v podman >/dev/null || { echo "neither PostgreSQL ($BIN) nor podman found"; exit 1; }
    podman run -d --name $NAME -e POSTGRES_PASSWORD='s3gr3do@x' -e POSTGRES_USER=p21 \
        -p 127.0.0.1:$PORT:5432 -v "$W":/certs:ro --entrypoint sh docker.io/library/postgres:17-alpine -c \
        'cp /certs/server.crt /certs/server.key /etc/ && chown postgres /etc/server.* && chmod 600 /etc/server.key &&
         exec docker-entrypoint.sh postgres -c ssl=on -c ssl_cert_file=/etc/server.crt -c ssl_key_file=/etc/server.key' >/dev/null || exit 1
    sql() { podman exec -e PGPASSWORD='s3gr3do@x' $NAME psql -h 127.0.0.1 -U p21 -d postgres -qtAc "$1"; }
    for i in $(seq 60); do sql "show ssl" 2>/dev/null | grep -q on && break; sleep 1; done
fi
sql "CREATE DATABASE p21vm" && sql "CREATE DATABASE p21native" || exit 1
P21_DEBUG_MEM=1; export P21_DEBUG_MEM
mkdir "$W/app" && touch "$W/app/p21.mod" && ln -s "$ROOT" "$W/app/pg" && cp "$ROOT/tests/pg_test.p21" "$W/app/"
"$P21C" build "$W/app/pg_test.p21" -o "$W/native" || exit 1
url() { echo "postgres://p21:s3gr3do%40x@127.0.0.1:$PORT/p21$1?sslmode=verify-full&sslrootcert=$W/server.crt"; }
P21_PG_URL=$(url vm) "$P21C" run "$W/app/pg_test.p21" >"$W/vm.out" 2>&1 &
P21_PG_URL=$(url native) "$W/native" >"$W/native.out" 2>&1 &
wait
fail=0
for m in vm native; do
    if cmp -s "$W/$m.out" "$ROOT/tests/expected.txt"; then echo "ok   pg [$m]"
    else echo "FAIL pg [$m]"; diff "$ROOT/tests/expected.txt" "$W/$m.out"; fail=1; fi
done
P21DOC=${P21DOC:-$(dirname "$P21C")/p21doc}
if [ -x "$P21DOC" ]; then
    sql "CREATE ROLE postgres SUPERUSER LOGIN PASSWORD 'secret'"
    if env -u P21_DEBUG_MEM P21C="$P21C" P21DOC_PORTS=5432="$PORT" "$P21DOC" check "$ROOT" >"$W/doc.out" 2>&1; then echo "ok   pg [examples]"
    else echo "FAIL pg [examples]"; cat "$W/doc.out"; fail=1; fi
fi
exit $fail
