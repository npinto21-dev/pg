---
title: Loading and extracting many rows
order: 4
---
`COPY` is much faster than one `INSERT` per row. It is all or nothing: any error leaves
no rows. The functions given to `CopyIn` and `CopyOut` cannot use the same connection.

## Conn.CopyRows

Inserts rows and returns how many.

- `table` — `table` or `schema.table`.
- `columns` — the names of the columns.
- `rows` — the values of each row, in the order of the columns.

### Example: Ten thousand rows at once

Build the rows and send them together.

```p21
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    conn.Exec("CREATE TEMP TABLE items (id serial PRIMARY KEY, name text, price numeric)", [])
    rows : db.Value[][] = []
    for (i := 1; i <= 10000; i++) { rows.push([db.Text($"item %i"), db.Int(i)]) }
    @conn.CopyRows("items", ["name", "price"], rows)
    @conn.Query("SELECT name FROM items WHERE price = 10000", []).Rows[0][0].Str()
    conn.Close()
}
```

```output
10000
item 10000
```

## Conn.CopyIn

Sends data already in a `COPY` format and returns the number of rows.

- `sql` — a `COPY ... FROM STDIN` statement.
- `next` — returns the next block of data, or an empty array at the end. An error cancels everything.

### Example: Loading a CSV file

The file is read and sent in pieces, so its size does not matter.

```p21
use p21.io
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    conn.Exec("CREATE TEMP TABLE items (id serial PRIMARY KEY, name text, price numeric)", [])
    file := io.Open("items.csv")
    sent := 0
    @conn.CopyIn("COPY items (name, price) FROM STDIN (FORMAT csv)", func() : u8[] {
        part := file.ReadAt(sent, 65536)
        sent += len(part)
        return part
    })
    file.Close()
    for (row in conn.Query("SELECT name, price FROM items ORDER BY id", []).Rows) { @"%1 %2", row[0].Str(), row[1].Str() }
    conn.Close()
}
```

```sh
printf 'pen,1.50\nink,4\n' > items.csv
p21c run main.p21
```

```output
2
pen 1.50
ink 4
```

## Conn.CopyOut

Receives data in a `COPY` format and returns the number of rows.

- `sql` — a `COPY ... TO STDOUT` statement.
- `sink` — receives each block of data.

### Example: Writing a table to a CSV file

`HEADER` puts the names of the columns in the first line.

```p21
use p21.io
use p21.db
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    conn.Exec("CREATE TEMP TABLE items (id serial PRIMARY KEY, name text, price numeric)", [])
    conn.Exec("INSERT INTO items (name, price) VALUES ('pen', 1.50), ('ink', 4)", [])
    io.WriteFile("items.csv", "")
    @conn.CopyOut("COPY items TO STDOUT (FORMAT csv, HEADER)", func(block: u8[]) { io.AppendBytes("items.csv", block) })
    conn.Close()
}
```

```sh
p21c run main.p21
cat items.csv
```

```output
2
id,name,price
1,pen,1.50
2,ink,4
```
