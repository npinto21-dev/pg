---
title: Pool
order: 2
---
A service uses a pool: each operation takes a free connection and returns it.

## NewPool

Creates a pool. The connections open when they are needed; only an invalid address
fails here.

- `url` — the address, as in `Connect`.
- `max` — the most connections open at once. Beyond it, tasks wait for a free one.

## Pool

A set of connections, shared by every task.

- `MaxIdleMs` — a connection unused for longer than this is replaced before the next use. 60000 at the start; some hosted servers close idle connections.

## Pool.Query

Runs a statement and returns every row.

- `sql` — the statement, with `$1`, `$2`, ... in the place of each value.
- `args` — the values, in order. They are never joined to the SQL, which prevents injection.

```p21
found := pool.Query("SELECT name FROM items WHERE id = $1", [db.Int(1)])
if (len(found.Rows) > 0) { @found.Get(0, "name").Str() }
```

## Pool.Exec

Runs a statement and returns the number of rows affected.

- `sql` — the statement, with `$1`, `$2`, ... in the place of each value.
- `args` — the values, in order.

## Pool.Tx

Runs a function inside a transaction, on a connection of its own. It commits when the
function ends, and rolls back when it raises an error, which reaches the caller.

- `f` — receives the connection. Use that one, not the pool, for everything in the transaction.

```p21
pool.Tx(func(c: *pg.Conn) {
    _, err := c.Exec("UPDATE accounts SET balance = balance - 10 WHERE id = $1", [db.Int(1)])
    if (err != null) { error(err) }
    _, err2 := c.Exec("UPDATE accounts SET balance = balance + 10 WHERE id = $1", [db.Int(2)])
    if (err2 != null) { error(err2) }
})
```

## Pool.Stats

The number of open and free connections and the maximum, as text.

## Pool.Close

Closes the free connections; those in use close when they are returned.
