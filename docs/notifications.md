---
title: Notifications
order: 5
---
PostgreSQL delivers short messages between sessions. Nothing is stored: a program that
is not listening loses them.

```p21
conn.Listen("orders")
while (true) {
    note, err := conn.WaitNotification(30000)
    if (err != null and err.kind == "timeout") { continue }
    if (err != null) { error(err) }
    @"%note.Channel: %note.Payload"
}
```

## Conn.Listen, Conn.Unlisten

Start and stop receiving the messages of a channel. Keep one connection just for this.

- `channel` — the name of the channel.

## Conn.Notify

Sends a message. Inside a transaction, it leaves only on commit.

- `channel` — the name of the channel.
- `payload` — the text, up to about 8000 bytes.

## Conn.WaitNotification

Waits for the next message. While it waits, other statements on this connection wait too.
Fails with the kind `timeout` when none arrives in time.

- `ms` — the longest wait in milliseconds; -1 waits forever.

## Notification

A message received.

- `Channel` — the channel.
- `Payload` — the text.
- `Pid` — the server process of the session that sent it.
