# Background work

`moi/async` runs Scheme work on Chez threads. A worker receives a progress procedure and a cancellation predicate and returns one value. Start it as an effect. Only the application thread delivers events, updates the model and draws.

```scheme
(import
  moi
  moi/async)

(defevent update [model event]
  (on :start []
    => (moi/with-effects model
         (async/perform :count
           (fn [progress! cancelled?]
             (let loop [i 0]
               (cond (when (cancelled?) => #f)
                 (when (= i 10000) => i)
                 (else =>
                   (when (zero? (mod i 1000)) (progress! i))
                   (loop (+ i 1))))))
           5)))
  (on :stop-count []
    => (moi/with-effects model (async/cancel :count)))
  (on :worker [:count status value]
    when (memq status '(progress done))
    => value)
  (else => model))
```

`(async/perform key work [timeout [lane]])` accepts a timeout in seconds or `#f`. Use an immutable key. Starting another job or subscription with an equal key cancels the previous one. From 0.78.0, cancellation also removes undelivered results from the application queue, even after the job finished or a source reached EOF. Events already handled, ordinary dispatches and external writes are unaffected. Cancel page-owned keys when leaving a screen. Give independent screens distinct keys, for example `(list 'preview page-id)`.

| Event | Meaning |
| --- | --- |
| `(worker key progress value)` | Latest progress since the last poll |
| `(worker key done value)` | Work returned a value |
| `(worker key failed condition)` | Work raised a Scheme condition |
| `(worker key timeout #f)` | The deadline elapsed before completion |

The queue holds up to 64 jobs with four running at once. Jobs with the same non-false lane run in submission order, even when they have different keys. Time spent waiting counts toward a deadline. An application paused by the OS receives pending results after resuming.

Cancellation is cooperative. Check `cancelled?` periodically and use bounded timeouts for blocking I/O. A deadline cannot roll back external side effects. Shutdown cancels outstanding jobs and joins running threads before Chez exits. Long-running code that ignores cancellation delays shutdown.

Pass immutable data across threads. Do not call UI, graphics or device functions from a worker. Open thread-owned resources inside the work procedure and release them with `dynamic-wind` or a scoped helper.

## Finishing a write on exit

Return `(async/flush key seconds)` from `stop` after the final write, or use it alone to wait for an existing job. [Folio](../examples/folio/main.moi) does both. A close can arrive without a prior pause. Save regularly too, since an OS can kill the process without delivering either event.

```scheme
(on :stop []
  => (moi/with-effects state
       (write-draft state)
       (async/flush :draft 2)))
```

Here `write-draft` returns a worker effect keyed by `:draft`. The app thread waits for that job, including any earlier work in the same lane. No further updates run. If no job remains, the effect returns immediately. Flush each essential key explicitly. Waiting for one key preserves the result of other keys, including failures. Waiting does not start unrelated queued jobs or later jobs on the same lane. A worker exception or elapsed budget triggers an effect failure and ends the remaining stop effects. Choose a positive timeout in seconds up to 30. Expiry requests cancellation. Final thread joins still require cooperative workers and finite I/O timeouts.

## Conditional work

When a selection changes, load its preview or cancel the previous request if nothing is selected. Before, both branches needed the same key.

```scheme
(if path
    (async/perform 'preview
      (fn [report stopped?] (read-preview path stopped?)) 12)
    (async/cancel 'preview))
```

After, `perform-when` constructs one effect for that key.

```scheme
(async/perform-when path ['preview 12] (report stopped?)
  (read-preview path stopped?))
```

The condition and key run once, in that order. The bracketed group accepts a key, an optional timeout in seconds and an optional lane. Pass `#f` for an unlimited timeout. Only a true condition evaluates the timeout and lane, then schedules the body when the loop executes the effect. A false condition produces a cancellation effect. Check `stopped?` between expensive steps. Replacement and cancellation suppress stale results but cannot interrupt a blocking native call. Emit the effect on selection changes so unrelated events leave the job running.

## SQLite

Import `moi/database` and use `database/perform` for a worker-owned connection. Create the storage root once and reuse it.

```scheme
(database/perform 'read-notes root "folio.db" migrations
  (fn [db progress! cancelled?]
    (database/query db "SELECT id, title FROM note WHERE folder = ?" "Travel"))
  5)
```

The worker opens the database, runs pending migrations, calls the procedure, then closes the connection even if the procedure raises an exception. Return rows or another value independent of the connection. Do not retain the handle. Requests for the same root object and filename run in order. Use different keys for operations that must all run. Reuse a key only when the latest result supersedes earlier ones.

A timeout or cancellation suppresses a late result. It cannot undo a write that SQLite has committed. Use `database/transaction` for atomic changes. Check cancellation between batches and raise an exception inside a transaction if it must roll back.

## JSON

`moi/json` works on Scheme strings. Use `utf8->string` and `string->utf8` at the byte boundary.

```scheme
(import
  moi/json)

(def note (json/object (cons "title" "Morning") (cons "tags" '#("Home"))))
(def wire (json/stringify note))
(json/ref (json/parse wire) "title")  ; "Morning"
```

Objects keep their member order. Use `json/object?` to test for one, `json/members` to get a list of key/value pairs and `(json/ref obj key [default])` for lookup. A missing key defaults to `#f`. Choose a distinct default when a value can be false. Arrays are vectors. JSON null is `json/null-value`. Integers without a decimal point or exponent stay exact. Other numbers use finite floating point.

The codec rejects duplicate object keys, invalid escapes, unpaired surrogates, nonfinite numbers, numbers longer than 1,024 characters and values deeper than 128 levels. Parsing accepts one complete value and raises a condition on malformed input.

## Base64

Use `moi/base64` to carry bytes through text protocols. The default `:standard` alphabet uses `+` and `/`. Select `:url` for `-` and `_`. Both use [RFC 4648](https://www.rfc-editor.org/rfc/rfc4648.html#section-3) padding. A protocol requiring unpadded tokens has a different wire format.

```scheme
(import
  moi/base64)

(def packet #vu8(251 255))
(base64/encode packet)        ; "+/8="
(base64/encode packet :url)   ; "-_8="
(base64/decode "-_8=" :url)   ; #vu8(251 255)
```

Decoding raises an error on whitespace, non-ASCII text, the wrong alphabet, missing or surplus padding, trailing data or nonzero unused bits. Encoding has no line breaks. Convert UTF-8 explicitly with `string->utf8` or `utf8->string`. Base64 provides no confidentiality or authentication.

### Process a stream

Create one codec per message on the thread doing the work. Consume the return value of each call **in order**. An update can emit an empty result. Pass an optional zero-based offset and count to process part of a buffer. These count bytes on input to the encoder and characters on input to the decoder.

```scheme
(import
  moi/base64)

(def writer (base64/encoder :url))
(base64/update! writer #vu8(0 251 255) 1 2)  ; ""
(base64/finish! writer)                     ; "-_8="

(def reader (base64/decoder :url))
(base64/update! reader "-_")                ; #vu8()
(base64/update! reader "8=")                ; #vu8(251 255)
(base64/finish! reader)                     ; #vu8()
```

Call `finish!` once, even after an empty update. It emits any final padded text or checks for a truncated quartet. Discard a failed or finished codec. Never commit partial output if a later chunk or finish fails. A codec copies at most two pending bytes or three pending characters across calls. Bound total input separately and run large transfers on a worker. See the [release probe](../tests/fixtures/base64/main.moi) for a complete streaming loop.

## HTTP and HTTPS

Return a `request` effect from your update procedure. Each request runs on a worker. For example, this loads an object from a local server, keeps the previous model on failure and stores the title on success.

```scheme
(import
  moi
  moi/http
  moi/json)

(defevent update [model event]
  (on :start []
    => (moi/with-effects model
         (http/request :note "GET" "http://127.0.0.1:8080/note"
           '(("Accept" . "application/json")) #f 5 65536)))
  (on :worker [:note :done response]
    when (= (http/status response) 200)
    => (guard (e [else model])
         (json/ref (json/parse (http/text response)) "title" model)))
  (else => model))
```

`(http/request key method url [headers [body [seconds [limit]]]])` accepts `"GET"`, `"HEAD"`, `"POST"`, `"PUT"`, `"PATCH"` or `"DELETE"`. Pass an association list of ASCII header pairs and a string, bytevector or `#f` for the body. GET and HEAD take no body. The default timeout is 15 seconds and the default response limit is 4 MiB. Choose a timeout from 0.001 to 300 seconds and a positive byte limit up to 64 MiB. Uploads are limited to 64 MiB.

An HTTP response, including a redirect or 404, arrives as `done`. Use `http/response?`, `http/status`, `http/headers`, `(http/header response name)`, `http/body` for a bytevector or `http/text` for UTF-8. Header lookup is case insensitive and returns the first value or `#f`. A transport error raises a condition on the worker. Handle both `failed` and `timeout`. Cancellation stops delivery. In-flight native I/O may continue until its timeout.

Use `http/fetch` with the same arguments after the key inside an existing worker to compose multiple requests or parse a large response off the UI thread. It blocks the calling thread. Check `cancelled?` between operations.

Use HTTPS with percent-encoded URLs. Credentials in the URL and fragments are rejected. Only `127.0.0.1` and `localhost` accept cleartext. On Android these refer to the device itself. The client uses platform trust checks, leaves redirects to the caller and does not persist cookies. Avoid passing credentials to a redirect target without checking its origin.

Scheme validates requests, schedules work and decodes JSON. The HTTP transport uses WinHTTP on Windows, [URLSession on macOS](macos.md), [libsoup 3 on Linux](linux.md#http-and-websockets) and OkHttp 5.3.2 on Android. Importing the transport adds the Android Internet permission and resolves the client through Gradle on the first build. Restart `moi dev` after adding the first network import to an Android app. Using `moi/json` alone adds no network dependency.

## Streaming downloads

For a file that might be larger than memory, choose a byte limit and a
[file document](documents.md#streaming-files). Return an effect from the
update function. Here the model holds the byte count and status.

```scheme
(import
  moi
  moi/http
  moi/async)

(defstruct Transfer { .bytes 0 .status :idle })

(defevent update [model event]
  (on :start [url target]
    => (moi/with-effects (Transfer-new { .status :running })
         (http/download :archive url target (* 256 1024 1024) '() 120)))
  (on :worker [:archive :progress count]
    => (Transfer-update model { .bytes count }))
  (on :worker [:archive :done count]
    => (Transfer-new { .bytes count .status :saved }))
  (on :worker [:archive state reason]
    => (Transfer-update model { .status state }))
  (on :stop []
    => (moi/with-effects (Transfer-update model { .status :cancelled })
         (async/cancel :archive)))
  (else => model))
```

`http/download` performs a GET. After the limit, pass optional header pairs
and a timeout in seconds (default 60, maximum 300). The limit is a nonnegative
fixnum in bytes. Zero allows only empty content. Progress is cumulative and
the worker queue can coalesce updates. Wait for `done` before opening a file.
Timeout or failure may follow the last progress event. Cancellation suppresses
further events. Workers check between chunks and before local replacement.
A blocked native call may run until its deadline. Cancellation cannot undo
a completed replacement or roll back an Android provider.

On an existing worker, call `(http/download! url target limit '() 60 report stopped?)`.
It returns the byte count or raises. The two callbacks are optional as a pair.
Both forms reject redirects, non-2xx responses, partial responses (206 or
Content-Range), byte overflow and early EOF against a declared length.
For close-delimited bodies without a length the only end marker is EOF.
Verify application-specific expectations separately if completeness matters.
The [buffered HTTP APIs](#http-and-https) retain their existing upload limits.

For a parser, use `(http/call-with-response url limit proc [headers [seconds]])`
on a worker. It passes `proc` a response and a scoped binary input port,
then returns the callback result. Inspect `http/status` and `http/headers`
even for errors. The response body's bytevector is empty. Consume bytes from
the port, one bounded read at a time. Returning early closes the connection
without downloading the rest. Only reading through EOF checks the entire
payload. A declared length over budget can fail before the callback.

```scheme
(http/call-with-response url 1048576
  (fn [response input]
    (and (= 200 (http/status response))
      (get-bytevector-n input 16))))
```

## WebSockets

`moi/websocket` opens a connection on a worker and closes it when the callback returns or raises a condition. This effect sends a text message to a local echo server and returns the reply as `(worker echo done value)`.

```scheme
(import
  moi/websocket)

(websocket/perform 'echo "ws://127.0.0.1:8080/socket"
  (fn [send! receive! report! cancelled?]
    (send! "Hello")
    (receive!)))
```

`(websocket/perform key url work [headers [seconds [limit]]])` accepts `wss://` URLs and local `ws://` URLs. Headers follow the HTTP rules. The default timeout is 10 seconds per connection or I/O operation. The default message limit is 1 MiB. The same ranges as HTTP apply. `(websocket/call-with-websocket url work [headers [seconds [limit]]])` runs in the current worker and calls `work` with just `send!` and `receive!`.

- Pass a string or bytevector to `send!`. Read complete messages in order with `receive!`. A close frame produces an EOF object. An I/O error or timeout raises a condition.
- Keep both procedures inside the callback and on its thread. A connection occupies one worker. Cancellation takes effect between operations. Set the timeout to bound a blocked receive.
- For streams, accumulate required messages in the worker and return the result. Progress events can coalesce. Use them for snapshots or counts.
- On Linux and Android the inbox accepts up to 32 waiting messages with a combined size up to the configured limit. Overflow ends the connection. The limit applies after libsoup or OkHttp has assembled a message, so it cannot bound the transport’s peak allocation. Windows checks the limit while reassembling fragments. macOS sets the URLSession message limit and checks the received byte length before returning data to Scheme.

## Watching an event source

Return `async/watch` from update when an external source can signal that data is ready. This effect works with buffered callbacks, inboxes and subscriptions. It takes no slot in the worker pool.

```scheme
(moi/with-effects model
  (async/watch 'inbox
    (fn [wake!]
      (let [detach! (attach! wake!)]
        (values next-event! detach!)))))
```

Here `attach!` and `next-event!` belong to the source. Setup receives a zero-argument `wake!` procedure. Store data in a thread-safe buffer before calling it from any thread. Repeated wakes coalesce. Setup returns two procedures. The first runs on the app thread and must return immediately with one application event, `#f` for now empty, or `(eof-object)` for finished. The second detaches the producer, even on exit or an error. Set up cleanup for partially created resources yourself if setup throws.

The loop checks once on registration and on wakeup. Each pass reads up to 16 events per source and divides the budget among active sources. There can be 64 subscriptions at once. Queued events already accepted by the app keep their order. Key replacement, `async/cancel` and shutdown detach subscriptions and ignore late wakeups. Watches share keys with `async/perform`. A suspended app leaves subscriptions with their producers until resume. Workers can complete in the background. Progress coalesces in the worker mailbox. When space runs low in the 1,024-event queue, the runtime divides the free slots among subscriptions and workers. With fewer slots than producers, turns rotate across polls. A final result takes priority over progress when only one slot is available. Completed jobs free their worker slot even if delivery has to wait. Keep a bound on producer buffers and choose an overflow policy.

[Relay](../examples/relay) uses the [moi-channels](https://github.com/moi-meta/moi-channels) package to feed two concurrent producers into one event source. Use `moi add moi-channels@0.4.0` and import `moi-channels:channels` plus `moi-channels/app:inbox`. Return `(inbox/listen 'updates port (fn [x] (list 'result x)))` as an effect for a channel named `port`. A closed, drained inbox detaches automatically. Channel timeouts are milliseconds. Worker deadlines in `async/perform` use seconds.
