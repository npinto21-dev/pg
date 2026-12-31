---
title: Getting started
order: 1
---
`pg` speaks the PostgreSQL protocol directly, without libpq. While it waits for the
server, the other tasks of the program keep running. Values and results come from
`p21.db`, in the standard library, and are the same for every database package.

Add the import, then run `p21c mod tidy .` to download the package and pin its
version in `p21.lock`.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    pool := pg.NewPool("postgres://postgres:secret@127.0.0.1:5432/postgres", 10)
    pool.Exec("DROP TABLE IF EXISTS doc_items", [])
    pool.Exec("CREATE TABLE doc_items (id serial PRIMARY KEY, name text)", [])
    pool.Exec("INSERT INTO doc_items (name) VALUES ($1)", [db.Text("pen")])
    for (row in pool.Query("SELECT id, name FROM doc_items", []).Rows) { @"%1 %2", row[0].Int(), row[1].Str() }
    pool.Close()
}
```

```output
1 pen
```

Across a network, add `?sslmode=verify-full` to the address: see [Connection](connection.md).

Errors have the kind `db`. Those of the server carry the code:
`ERROR: duplicate key value (SQLSTATE 23505)`. After one, the connection remains usable.

The examples of this documentation are complete. To try one, save it as `main.p21` in an empty folder and run
`p21c mod tidy .` once. Then use the commands below it, or `p21c run main.p21` when there are none. A line that ends in `&` leaves the program running: wait for it to start before the next line, and
stop it with `kill %1`.
They expect PostgreSQL on port 5432, with the user `postgres` and the password `secret`.

## Types

| PostgreSQL | `db.Value` |
|---|---|
| `int2`, `int4`, `int8`, `oid` | integer |
| `float4`, `float8` | float |
| `bool` | integer 0 or 1; read it with `Bool()` |
| `bytea` | bytes |
| the others: `numeric`, dates, `json`, `uuid`, ... | text |

## Code that works with any database

`*pg.Conn` and `*pg.Pool` satisfy the interface `db.Conn`. A function that receives
`db.Conn` does not depend on this package. The SQL still has to suit both databases:
PostgreSQL writes parameters as `$1`, SQLite as `?`.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func count(c: db.Conn) : int { return c.Query("SELECT count(*) FROM pg_database WHERE datname = 'postgres'", []).Rows[0][0].Int() }

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    @count(&conn)
    conn.Close()
}
```

```output
1
```
