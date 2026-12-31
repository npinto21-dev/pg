# pg

PostgreSQL client for Pinto21, written in the language itself: no libpq. SCRAM and
TLS, prepared statements, connection pool, `COPY`, `LISTEN`/`NOTIFY` and cancellation.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    pool := pg.NewPool("postgres://brigitte:secret@127.0.0.1:5432/shop?sslmode=verify-full", 10)
    rows := pool.Query("SELECT name FROM items WHERE price > $1", [db.Float(1.5)])
    for (row in rows.Rows) { @row[0].Str() }
    pool.Close()
}
```

`p21c mod tidy .` downloads the package and pins its version.

- [Getting started](docs/index.md)
- [Full reference](docs/reference.md)
- [Changelog](CHANGELOG.md)

`tests/run.sh` runs the tests against a temporary PostgreSQL 17, from Homebrew
(`P21_PG_BIN` for another folder) or podman.
