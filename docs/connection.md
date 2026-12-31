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

```p21
c := pg.Connect("postgres://brigitte:secret@db.example.com/shop?sslmode=verify-full")
@"%1, TLS: %2", c.ServerVersion(), c.Secure()
c.Close()
```

## Conn

A connection.

- `Params` — what the server reports about itself, such as `server_version` and `TimeZone`.

## Conn.Query

Runs a statement and returns every row, also from `INSERT ... RETURNING`.

- `sql` — the statement, with `$1`, `$2`, ... in the place of each value.
- `args` — the values, in order.

## Conn.Exec

Runs a statement and returns the number of rows affected.

- `sql` — the statement, with `$1`, `$2`, ... in the place of each value.
- `args` — the values, in order.

## Conn.Begin, Conn.Commit, Conn.Rollback

Start, keep and undo a transaction. They do not reserve the connection: when several
tasks share it, use `Pool.Tx`.

## Conn.Cancel

Interrupts the statement in progress. Call it from another task: the statement fails
with SQLSTATE 57014 and the connection remains usable.

```p21
report := spawn(func() : db.Result { return conn.Query("SELECT pg_sleep(60)", []) })
conn.Cancel()
_, err := await(report)
```

## Conn.ServerVersion

The version of the server, such as `17.6`.

## Conn.Secure

Tells whether the connection uses TLS.

## Conn.Close

Ends the session.

## Conn.Prepare

Analyses a statement once on the server, to run it many times.

- `sql` — the statement, with `$1`, `$2`, ... in the place of each value.

```p21
insert := conn.Prepare("INSERT INTO items (name) VALUES ($1)")
for (name in ["pen", "ink"]) { insert.Exec([db.Text(name)]) }
insert.Close()
```

## Stmt

A prepared statement, valid only on its connection.

## Stmt.Query

Runs the statement and returns every row.

- `args` — the values, in order.

## Stmt.Exec

Runs the statement and returns the number of rows affected.

- `args` — the values, in order.

## Stmt.Close

Releases the statement on the server.
