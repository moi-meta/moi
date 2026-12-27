# Touch input fixture

Inject SDL events into a disposable release probe. No hardware required.

Run `moi test --suite multitouch --target windows` or select an Android
ABI and a dedicated emulator serial. The fixture checks pinch and tap
order, then feeds a slider 108 events in one batch. The sample number
travels in the timestamp. Odd samples are on the left and even ones on
the right, so a stale coordinate or timestamp fails independently.
The expected sequence in `tests/multitouch.ss` covers the 32-event limit,
synthetic mouse motion, a key boundary, cancellation, multiple devices
and stylus input through both SDL pointer mappings.
