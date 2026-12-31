---
title: Notifications
order: 5
---
PostgreSQL delivers short messages between sessions. Nothing is stored: a program that
is not listening loses them.

## Conn.Listen, Conn.Unlisten

Start and stop receiving the messages of a channel. Keep one connection just for this.

- `channel` — the name of the channel.

### Example: Only while it matters

After `Unlisten`, the messages of the channel stop.

```p21
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    conn.Listen("doc_listen")
    conn.Notify("doc_listen", "one")
    @conn.WaitNotification(1000).Payload
    conn.Unlisten("doc_listen")
    conn.Notify("doc_listen", "two")
    _, err := conn.WaitNotification(200)
    @err.kind
    conn.Close()
}
```

```output
one
timeout
```

## Conn.Notify

Sends a message. Inside a transaction, it leaves only on commit.

- `channel` — the name of the channel.
- `payload` — the text, up to about 8000 bytes.

### Example: Telling the others only when it is done

Inside a transaction, the message waits for `Commit`.

```p21
use p21@npinto21-dev/pg@v0

func main() {
    listener := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    listener.Listen("doc_notify")
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")

    conn.Begin()
    conn.Notify("doc_notify", "order 7")
    _, early := listener.WaitNotification(200)
    @early.kind
    conn.Commit()
    @listener.WaitNotification(1000).Payload
    listener.Close()
    conn.Close()
}
```

```output
timeout
order 7
```

## Conn.WaitNotification

Waits for the next message. While it waits, other statements on this connection wait too.
Fails with the kind `timeout` when none arrives in time.

- `ms` — the longest wait in milliseconds; -1 waits forever.

### Example: Waiting without end, and stopping

A `timeout` is only a pause: go round again. Any other error ends the task.

```p21
use p21.async
use p21@npinto21-dev/pg@v0

func main() {
    listener := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    listener.Listen("doc_wait")
    work := spawn(func() {
        while (true) {
            note, err := listener.WaitNotification(30000)
            if (err != null and err.kind == "timeout") { continue }
            if (err != null) { return }
            if (note.Payload == "stop") { return }
            @"received %note.Payload"
        }
    })
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    for (text in ["order 7", "order 8", "stop"]) { conn.Notify("doc_wait", text) }
    await(work)
    listener.Close()
    conn.Close()
}
```

```output
received order 7
received order 8
```

## Notification

A message received.

- `Channel` — the channel.
- `Payload` — the text.
- `Pid` — the server process of the session that sent it.

### Example: Two channels in one connection

`Channel` says which one the message came from.

```p21
use p21@npinto21-dev/pg@v0

func main() {
    conn := pg.Connect("postgres://postgres:secret@127.0.0.1:5432/postgres")
    conn.Listen("doc_orders")
    conn.Listen("doc_payments")
    conn.Notify("doc_payments", "42")
    note := conn.WaitNotification(1000)
    @"%note.Channel: %note.Payload"
    @note.Pid > 0
    conn.Close()
}
```

```output
doc_payments: 42
true
```
