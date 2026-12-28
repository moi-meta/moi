# System integration

Use [system preferences and permissions](system.md) for OS settings, browser handoff and camera access. For playback controls on the Android lock screen, use a [media session](media-session.md) so play and pause commands reach the app.

## Local notifications

Import `moi/notifications` for ordinary alerts. On Android this adds `POST_NOTIFICATIONS` to the app manifest. Music players that only need transport controls can use [media sessions](media-session.md) alone.

Use `query!` for a fresh permission check. Ask for permission with `request!` when the user turns alerts on. A Windows or Linux desktop may accept notifications without exposing its authorization policy.

```scheme
(import
  moi/notifications)

(defn posted [result]
  (printf "Notification result ~a~n" result))

(defn finished [permission]
  (when (memq permission '(granted unknown))
    (notifications/post! 7 "Export complete" "Your recording is ready." posted)))

;; In a user action, with the application loop running
(notifications/request! finished)
```

| Call | Meaning |
| --- | --- |
| `(notifications/query! reply)` | Checks access without prompting. Expect `granted`, `prompt`, `denied`, `unknown` or `unavailable`. |
| `(notifications/post! id title body reply)` | Posts or replaces one alert. Expect `submitted`, `denied`, `prompt`, `failed` or `unavailable`. The OS decides whether to display it. |
| `(notifications/withdraw! id reply)` | Withdraws by notification ID. Expect `withdrawn`, `unavailable` or `failed`. |
| `(notifications/stop! ticket)` | Stops a pending request by its ticket. Returns true once and delivers `cancelled`. An operation already handed to the OS can still finish. Use `withdraw!` to remove its alert. |

The first three calls return a ticket or `#f` if admission fails. They share one serial worker with 16 slots and a three-second deadline including queue time. A full queue replies `busy` immediately. An unavailable worker replies `unavailable`. Handle `timeout` and `cancelled` as terminal results too. Replies run on the application thread. Pausing delays delivery. Shutdown discards outstanding callbacks. A late reply cannot reach a new request. The deadline covers the service call, excluding time a user spends in the separate OS permission prompt.

Use IDs 1–65535 and nonempty titles and bodies without NUL, up to 120 and 4096 characters respectively. Reusing an ID updates the alert where the service supports it. A request ticket and an alert ID have different lifetimes.

- `status` returns the last observed status, initially `unknown`. Android and macOS schedule a refresh when the last sample is at least half a second old. Use `query!` when your next action depends on the answer.
- `show!` returns `submitted` for queue admission and can report known denials, `prompt`, `busy` or `unavailable`. `cancel!` returns whether the withdrawal was queued. Use the callback forms to observe the service result.
- `request!` may call back immediately. Android uses a separate Notifications channel. After refusal it reports `denied` for this session until access is observed again. Android 13 and later may require a trip to system settings. Never request again in a loop.
- macOS uses the system notification center in an app bundle. Windows uses transient shell balloons, which may shorten long messages. Linux requires a session bus and a desktop notification service. Windows and Linux return `unknown` for permission and track IDs during the current process. The desktop backends are experimental.

## Sharing text

Call `(share/text! "Trip" itinerary)` from a user action after importing `moi/share`. The title can contain up to 120 characters and the text up to 65536. Handle `opened`, `busy` and `unavailable`. The title is a hint that targets can ignore.

Android and macOS deliver `(share selected)` or `(share cancelled)`. Android can also report `(share failed)` if it cannot start the chooser. Windows reports a target selection where available and has no reliable dismissal event. Never wait indefinitely for a result. A selection does not confirm delivery. Linux returns `unavailable` for the sheet.

Use `(share/offer! "Trip" itinerary 'copy)` for a button explicitly labeled **Share or copy**. If opening the sheet returns `unavailable`, the chosen fallback runs once. The result is `copied`, `drafted` or `unavailable`. Other sheet results pass through. Cancellation, asynchronous failure and busy pickers never trigger another action. Always ask before copying sensitive data. See the [reading log](../examples/reading.moi).

Use `'none` for no fallback or `'email` to offer a draft. The email option and `(share/email! "Trip" itinerary)` require a single-line subject and up to 4096 characters of text. Some mail clients limit URL length. The user chooses recipients and decides whether to send.

## Desktop menus

```scheme
(import
  moi/menus)

(def actions '((1 "Show library") (2 "Open file")))
(menus/install! "Music" actions)
(menus/tray! "icon.png" "My player" actions)
;; On a context click
(menus/popup! actions)
```

All three operations return a boolean. Each takes up to 64 pairs with distinct integer IDs from 1 to 65535 and nonempty labels up to 256 characters. Listen for `(menu bar id)`, `(menu context id)` and `(menu tray id)` in the update function. A dismissed popup reports `(menu context cancelled)`. Native tracking can block the caller until dismissal. Use stable IDs across replacements.

- `install!` replaces a single menu group on the primary window on Windows or the application menu on macOS. To remove it pass `'()` as the items. Linux has no portable application menu bar.
- `popup!` requires at least one item. It opens at the pointer. The experimental Linux backend loads GTK 3 on demand. A missing library or display returns false.
- `tray!` uses a PNG in the project's assets directory. Pass empty items to remove it. Tray availability and visibility depend on the desktop shell. Always keep an in-app way to access the same actions.
- Android returns false for all three. Use a visible overflow button and an in-app action sheet, offer a long press for context actions and use [media controls](media-session.md) for a background player.

For files and clipboard content, see [desktop drop events](windows.md) and [HTML with a plain-text fallback](services.md#clipboard-and-controllers).
