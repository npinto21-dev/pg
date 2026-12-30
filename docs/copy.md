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

```p21
conn.CopyRows("shop.items", ["name", "price"], [[db.Text("pen"), db.Float(1.5)], [db.Text("ink"), db.Null()]])
```

## Conn.CopyIn

Sends data already in a `COPY` format and returns the number of rows.

- `sql` — a `COPY ... FROM STDIN` statement.
- `next` — returns the next block of data, or an empty array at the end. An error cancels everything.

```p21
blocks := ["1,pen\n", "2,ink\n"]
conn.CopyIn("COPY items FROM STDIN (FORMAT csv)", func() : u8[] {
    if (len(blocks) == 0) { return [] }
    return blocks.pop()#u8[]
})
```

## Conn.CopyOut

Receives data in a `COPY` format and returns the number of rows.

- `sql` — a `COPY ... TO STDOUT` statement.
- `sink` — receives each block of data.

```p21
conn.CopyOut("COPY items TO STDOUT (FORMAT csv)", func(block: u8[]) { @block#string })
```
