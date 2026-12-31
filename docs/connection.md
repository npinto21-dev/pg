---
title: Connection
order: 3
---
One connection runs one statement at a time; other tasks wait for their turn. Use one
directly for `LISTEN`, `COPY` or a script, and a pool for the rest.

## Connect

Connects and authenticates, with SCRAM-SHA-256, MD5 or a plain password, as the server asks.

- `url` — `postgres://user:password@host:port/database?option=value`. Write special characters as in any URL: `@` is `%40`.

| Option | Values |
|---|---|
| `sslmode` | `prefer` (default): TLS if the server has it; `disable`; `require`: TLS without checking the certificate; `verify-full`: TLS with the certificate and the name checked |
| `sslrootcert` | file with the certificate authority, for `verify-full` with a private one |
| `channel_binding` | `prefer` (default), `disable`, `require`: ties the authentication to the certificate of the server |

Use `verify-full` across a network: the other modes do not detect a false server.

### Example: A wrong password

The error says what happened, without showing the password.

```p21
use p21.str
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    @conn.Query("SELECT 'connected'", []).Rows[0][0].Str()
    conn.Close()

    _, err := pg.Connect("postgres://postgres:wrong@127.0.0.1:5432/postgres")
    @err.kind
    @str.Contains(err.message, "password")
}
```

```output
connected
db
true
```

## Conn

A connection.

- `Params` — what the server reports about itself, such as `server_version` and `TimeZone`.

### Example: What the server says about itself

`Params` is filled when the connection opens.

```p21
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    @conn.Params["server_encoding"]
    @conn.Params["is_superuser"]
    conn.Close()
}
```

```output
UTF8
on
```

## Conn.Query

Runs a statement and returns every row, also from `INSERT ... RETURNING`.

- `sql` — the statement, with `$1`, `$2`, ... in the place of each value.
- `args` — the values, in order.

### Example: Inserting and reading the new number

`RETURNING` gives columns of the rows that were inserted.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    conn.Exec("CREATE TEMP TABLE items (id serial PRIMARY KEY, name text, price numeric)", [])
    for (name in ["pen", "ink"]) {
        r := conn.Query("INSERT INTO items (name) VALUES ($1) RETURNING id, name", [db.Text(name)])
        @"%1 is number %2", r.Get(0, "name").Str(), r.Get(0, "id").Int()
    }
    conn.Close()
}
```

```output
pen is number 1
ink is number 2
```

## Conn.Exec

Runs a statement and returns the number of rows affected.

- `sql` — the statement, with `$1`, `$2`, ... in the place of each value.
- `args` — the values, in order.

### Example: An error that does not end the connection

The code `23505` means that the value is repeated. The connection still works.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    conn.Exec("CREATE TEMP TABLE users (email text UNIQUE)", [])
    @conn.Exec("INSERT INTO users VALUES ('brigitte@example.com')", [])
    _, err := conn.Exec("INSERT INTO users VALUES ('brigitte@example.com')", [])
    @err.message
    @conn.Exec("INSERT INTO users VALUES ('nuno@example.com')", [])
    conn.Close()
}
```

```output
1
ERROR: duplicate key value violates unique constraint "users_email_key" (SQLSTATE 23505)
1
```

## Conn.Begin, Conn.Commit, Conn.Rollback

Start, keep and undo a transaction. They do not reserve the connection: when several
tasks share it, use `Pool.Tx`.

### Example: Changing your mind

After `Rollback`, everything is as before `Begin`.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func count(conn: *pg.Conn) : int { return conn.Query("SELECT count(*) FROM items", []).Rows[0][0].Int() }

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    conn.Exec("CREATE TEMP TABLE items (id serial PRIMARY KEY, name text, price numeric)", [])
    conn.Begin()
    conn.Exec("INSERT INTO items (name) VALUES ('pen')", [])
    @count(&conn)
    conn.Rollback()
    @count(&conn)

    conn.Begin()
    conn.Exec("INSERT INTO items (name) VALUES ('ink')", [])
    conn.Commit()
    @count(&conn)
    conn.Close()
}
```

```output
1
0
1
```

## Conn.Cancel

Interrupts the statement in progress. Call it from another task: the statement fails
with SQLSTATE 57014 and the connection remains usable.

### Example: Giving up on a slow query

The query would take a minute. It ends after a fifth of a second.

```p21
use p21.async
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    report := spawn(func() {
        _, failed := conn.Query("SELECT pg_sleep(60)", [])
        if (failed != null) { @failed.message }
    })
    async.Sleep(200)
    conn.Cancel()
    await(report)
    @conn.Query("SELECT 'still working'", []).Rows[0][0].Str()
    conn.Close()
}
```

```output
ERROR: canceling statement due to user request (SQLSTATE 57014)
still working
```

## Conn.ServerVersion

The version of the server, such as `17.6`.

### Example: Refusing an old server

The first number is the one that matters.

```p21
use p21.str
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    major := str.ToInt(str.Split(conn.ServerVersion(), ".")[0])
    if (major < 14) { error("PostgreSQL 14 or newer is needed", "config") }
    @"good enough"
    conn.Close()
}
```

```output
good enough
```

## Conn.Secure

Tells whether the connection uses TLS.

### Example: Choosing not to use TLS

In your own computer it does not matter. Across a network, use `verify-full`.

```p21
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres?sslmode=disable")
    @conn.Secure()
    conn.Close()
}
```

```output
false
```

## Conn.Close

Ends the session.

### Example: Closing whatever happens

`defer` closes the connection when the function ends, also after an error.

```p21
use p21@npinto21-dev/pg@v0

func today() : string {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    defer conn.Close()
    return conn.Query("SELECT 'open until six'", []).Rows[0][0].Str()
}

func main() {
    @today()
}
```

```output
open until six
```

## Conn.Prepare

Analyses a statement once on the server, to run it many times.

- `sql` — the statement, with `$1`, `$2`, ... in the place of each value.

### Example: Many rows, one statement

For thousands of rows, [CopyRows](copy.md) is faster.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    conn.Exec("CREATE TEMP TABLE items (id serial PRIMARY KEY, name text, price numeric)", [])
    insert := conn.Prepare("INSERT INTO items (name) VALUES ($1)")
    for (name in ["pen", "ink", "book"]) { insert.Exec([db.Text(name)]) }
    insert.Close()
    @conn.Query("SELECT count(*) FROM items", []).Rows[0][0].Int()
    conn.Close()
}
```

```output
3
```

## Stmt

A prepared statement, valid only on its connection.

### Example: A statement kept for the whole program

It belongs to the connection that prepared it.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    double := conn.Prepare("SELECT $1::int * 2")
    for (n in [4, 21]) { @double.Query([db.Int(n)]).Rows[0][0].Int() }
    double.Close()
    conn.Close()
}
```

```output
8
42
```

## Stmt.Query

Runs the statement and returns every row.

- `args` — the values, in order.

### Example: The same question for several values

The server analyses the statement only once.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    conn.Exec("CREATE TEMP TABLE items (id serial PRIMARY KEY, name text, price numeric)", [])
    conn.Exec("INSERT INTO items (name, price) VALUES ('pen', 1.50), ('ink', 4)", [])
    price := conn.Prepare("SELECT price FROM items WHERE name = $1")
    for (name in ["pen", "ink"]) { @"%name costs %1", price.Query([db.Text(name)]).Rows[0][0].Str() }
    price.Close()
    conn.Close()
}
```

```output
pen costs 1.50
ink costs 4
```

## Stmt.Exec

Runs the statement and returns the number of rows affected.

- `args` — the values, in order.

### Example: Changing several rows

Each call gives how many rows changed.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    conn.Exec("CREATE TEMP TABLE items (id serial PRIMARY KEY, name text, price numeric)", [])
    conn.Exec("INSERT INTO items (name) VALUES ('pen'), ('pen'), ('ink')", [])
    remove := conn.Prepare("DELETE FROM items WHERE name = $1")
    for (name in ["pen", "book"]) { @"%name: %1", remove.Exec([db.Text(name)]) }
    remove.Close()
    conn.Close()
}
```

```output
pen: 2
book: 0
```

## Stmt.Close

Releases the statement on the server.

### Example: Releasing a statement

The connection goes on working.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    one := conn.Prepare("SELECT 1")
    @one.Query([]).Rows[0][0].Int()
    one.Close()
    @conn.Query("SELECT 2", []).Rows[0][0].Int()
    conn.Close()
}
```

```output
1
2
```
