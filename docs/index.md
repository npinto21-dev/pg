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
    pool := pg.NewPool("postgres://brigitte:secret@127.0.0.1:5432/shop?sslmode=verify-full", 10)
    pool.Exec("INSERT INTO items (name) VALUES ($1)", [db.Text("pen")])
    for (row in pool.Query("SELECT id, name FROM items", []).Rows) { @"%1 %2", row[0].Int(), row[1].Str() }
    pool.Close()
}
```

Errors have the kind `db`. Those of the server carry the code:
`ERROR: duplicate key value (SQLSTATE 23505)`. After one, the connection remains usable.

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

func count(c: db.Conn) : int { return c.Query("SELECT count(*) FROM items", []).Rows[0][0].Int() }
```
