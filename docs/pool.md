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

### Example: The first connection

Creating the pool does not connect. The first query does.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    pool := pg.NewPool("postgres://postgres:secret@127.0.0.1:5432/postgres", 10)
    @pool.Stats()
    @pool.Query("SELECT 1 + 1", []).Rows[0][0].Int()
    @pool.Stats()
    pool.Close()
}
```

```output
open=0 idle=0 max=10
2
open=1 idle=1 max=10
```

## Pool

A set of connections, shared by every task.

- `MaxIdleMs` — a connection unused for longer than this is replaced before the next use. 60000 at the start; some hosted servers close idle connections.

### Example: Ten tasks, three connections

Tasks wait for a free connection. They do not fail.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    pool := pg.NewPool("postgres://postgres:secret@127.0.0.1:5432/postgres", 3)
    pool.MaxIdleMs = 30000
    work : task[int][] = []
    for (i := 1; i <= 10; i++) {
        n := i
        work.push(spawn(func() : int { return pool.Query("SELECT $1::int * 2", [db.Int(n)]).Rows[0][0].Int() }))
    }
    @await(work)
    @pool.Stats()
    pool.Close()
}
```

```output
[2, 4, 6, 8, 10, 12, 14, 16, 18, 20]
open=3 idle=3 max=3
```

## Pool.Query

Runs a statement and returns every row.

- `sql` — the statement, with `$1`, `$2`, ... in the place of each value.
- `args` — the values, in order. They are never joined to the SQL, which prevents injection.

### Example: Finding by name, safely

The second name tries to change the query. It is only a name that nobody has.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func price(pool: *pg.Pool, name: string) : string {
    r := pool.Query("SELECT price FROM doc_query WHERE name = $1", [db.Text(name)])
    if (len(r.Rows) == 0) { return "we do not have it" }
    return r.Get(0, "price").Str()
}

func main() {
    pool := pg.NewPool("postgres://postgres:secret@127.0.0.1:5432/postgres", 10)
    pool.Exec("DROP TABLE IF EXISTS doc_query", [])
    pool.Exec("CREATE TABLE doc_query (name text, price numeric)", [])
    pool.Exec("INSERT INTO doc_query VALUES ('pen', 1.50)", [])
    @price(&pool, "pen")
    @price(&pool, "x' OR '1'='1")
    pool.Exec("DROP TABLE doc_query", [])
    pool.Close()
}
```

```output
1.50
we do not have it
```

## Pool.Exec

Runs a statement and returns the number of rows affected.

- `sql` — the statement, with `$1`, `$2`, ... in the place of each value.
- `args` — the values, in order.

### Example: Knowing how many rows changed

Zero rows is not an error.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    pool := pg.NewPool("postgres://postgres:secret@127.0.0.1:5432/postgres", 10)
    pool.Exec("DROP TABLE IF EXISTS doc_exec", [])
    pool.Exec("CREATE TABLE doc_exec (name text, price numeric)", [])
    @pool.Exec("INSERT INTO doc_exec VALUES ('pen', 1.50), ('ink', 4)", [])
    @pool.Exec("UPDATE doc_exec SET price = price * 2 WHERE name = $1", [db.Text("book")])
    pool.Exec("DROP TABLE doc_exec", [])
    pool.Close()
}
```

```output
2
0
```

## Pool.Tx

Runs a function inside a transaction, on a connection of its own. It commits when the
function ends, and rolls back when it raises an error, which reaches the caller.

- `f` — receives the connection. Use that one, not the pool, for everything in the transaction.

### Example: Moving money, or nothing at all

An account cannot go below zero. When that happens, the other one does not change either.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func move(pool: *pg.Pool, amount: int) {
    _, failed := pool.Tx(func(c: *pg.Conn) {
        _, err := c.Exec("UPDATE doc_accounts SET balance = balance + $1 WHERE id = 2", [db.Int(amount)])
        if (err != null) { error(err) }
        _, refused := c.Exec("UPDATE doc_accounts SET balance = balance - $1 WHERE id = 1", [db.Int(amount)])
        if (refused != null) { error(refused) }
    })
    if (failed != null) { error(failed) }
}

func show(pool: *pg.Pool) {
    for (row in pool.Query("SELECT id, balance FROM doc_accounts ORDER BY id", []).Rows) { @"account %1: %2", row[0].Int(), row[1].Int() }
}

func main() {
    pool := pg.NewPool("postgres://postgres:secret@127.0.0.1:5432/postgres", 10)
    pool.Exec("DROP TABLE IF EXISTS doc_accounts", [])
    pool.Exec("CREATE TABLE doc_accounts (id int, balance int CHECK (balance >= 0))", [])
    pool.Exec("INSERT INTO doc_accounts VALUES (1, 100), (2, 0)", [])
    move(&pool, 30)
    show(&pool)
    _, err := move(&pool, 500)
    @err != null
    show(&pool)
    pool.Exec("DROP TABLE doc_accounts", [])
    pool.Close()
}
```

```output
account 1: 70
account 2: 30
true
account 1: 70
account 2: 30
```

## Pool.Stats

The number of open and free connections and the maximum, as text.

### Example: Looking at a pool that is busy

Put this text in the logs when queries seem slow: if none is free, the pool is too small.

```p21
use p21.async
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    pool := pg.NewPool("postgres://postgres:secret@127.0.0.1:5432/postgres", 2)
    slow := spawn(func() { pool.Query("SELECT pg_sleep(0.3)", []) })
    async.Sleep(150)
    @pool.Stats()
    await(slow)
    @pool.Stats()
    pool.Close()
}
```

```output
open=1 idle=0 max=2
open=1 idle=1 max=2
```

## Pool.Close

Closes the free connections; those in use close when they are returned.

### Example: At the end of the program

Close it after the last query.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    pool := pg.NewPool("postgres://postgres:secret@127.0.0.1:5432/postgres", 2)
    @pool.Query("SELECT 'done'", []).Rows[0][0].Str()
    pool.Close()
}
```

```output
done
```
