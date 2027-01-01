# Declarative UI

The experimental [Android view host](native-views.md) adds keyed inline children and one optional footer. Use explicit bounds for an inline child. A ready dock resizes the SDL surface and the host recalculates the safe area. Subtracting its measured height again leaves a double gap. Native widgets cannot share a transform or opacity animation with SDL content.

Start a `.moi` screen with [named properties](views.md) for layouts, fields, controls, lists and overlays. Mix in `view/` constructors directly for programmatic composition. This guide covers the underlying constructors and the full interaction API.

Use `moi/view` in applications. For headless tests, import `moi/view/tree:view` to keep the same `view/` calls without SDL. A view returns one immutable element. Use ordinary Scheme functions to compose elements and pass data down from your model. Events travel back to the same update function as timers and effects. [Memoized components](reactive.md#memoized-ui) can also track local signals and update independently.

```scheme
(defview view [count]
  (view/inset 'page 20
    (view/column 'counter 12 'center
      (view/spacer 'top)
      (view/label 'value (format "Count  ~a" count))
      (view/button 'add "Add one" '(increment))
      (view/disabled (zero? count) (view/button 'clear "Reset" '(reset)))
      (view/spacer 'bottom))))
```

## Modifiers, components and lists

These forms work in both `(moi view)` and the SDL-free `(moi view tree)`.

```scheme
(defview task-title [key title [locked? #f]]
  (view/with ([view/disabled locked?]
               [view/on-submit (list 'save key)])
    (view/field key "Task name" title
      (fn [text] (list 'rename key text)))))

(defn task-list [tasks]
  (view/for (view/column 'tasks 8 'center) ([task tasks])
    (task-title (car task) (cdr task))))
```

- `view/with` expands to ordinary nested calls. The first modifier is outermost. Each receives the element as its last argument. An empty modifier list returns the element. Keep modifier arguments pure, since Scheme leaves procedure argument evaluation order unspecified.
- `defview` (or `view/define-component` in a Scheme library) defines a procedure that checks its result is one UI element. Optional positional arguments follow required ones. Omitted defaults run left to right and can use earlier arguments. The returned element keeps its own key and gains no wrapper node.
- `view/for` appends the mapped elements to the parent arguments using `apply`. It accepts one or more equal-length lists, in parallel. Use the item ID for the child key so reordering preserves focus. Empty lists produce a parent with no additional children. The usual sibling-key checks apply.

## Layout and identity

Use `row key gap alignment children ...`, `column key gap alignment children ...`, `stack key horizontal vertical children ...` or `inset key padding child`. Children follow the [layout constraints](layout.md). The root fills the supplied area. Inset centers its child. Use `(view/size width height element)` to change any child's constraints. A spacer fills spare space.

Every element has a key unique among its siblings. Keep keys stable when sorting, such as a contact ID instead of the row index. Reconciliation matches parent, key and element kind. A surviving node keeps its ID. Replacing the kind, reparenting or removing and reinserting a node creates a fresh ID. Reusing the same description with unchanged bounds and enabled state also reuses its arranged subtree.

## Scrolling and virtualized lists

Use `scroll-view` for a small group of controls. It measures the content along one axis and clips it to the viewport. Vertical is the default.

```scheme
(view/scroll-view 'settings
  (view/column 'options 8 'start
    (view/label 'heading "Preferences")
    (view/checkbox 'sounds "Sounds" sounds? '(toggle-sounds))
    (view/size #f 48 (view/scroll-view 'palette 'horizontal
      (view/row 'swatches 8 'center
        (view/size 180 48 (view/button 'day "Day" '(theme day)))
        (view/size 180 48 (view/button 'night "Night" '(theme night))))))))
```

The default, `(view/scroll-indicators 'auto viewport)`, reveals a thumb on edge hover or scrolling. Drag the thumb or click the track with a mouse. Touch drags scroll content, including at the edge. Automatic indicators fade when idle. Reduced motion skips the fade and shows feedback during drag or hover. Use `'always` for a persistent thumb or `'never` to hide it. Showing or hiding an indicator never changes the layout or available content width. Short content needs no thumb. The overlay uses the theme's `outline` color and `indicator` spacing for thickness. Vertical tracks follow the trailing edge in RTL. See [List](../examples/list.moi).

Use `(view/content-padding start top end bottom viewport)` or `(view/content-padding all viewport)` to scroll padding along with the content. Start and end follow layout direction. For example, `(view/content-padding 0 0 0 32 list-view)` reserves 32 logical units below the last item without adding another row.

Give horizontal items an explicit width and constrain nested viewports with `view/size` when the parent cannot infer the desired height. Controls keep their natural height in a vertical column. A flex spacer fills spare space.

For uniform lists use a fixed-height `lazy-column`. The [10,000-row example](../examples/list.moi) builds a button for each visible row plus up to two rows on either side. Use a vector for indexed access or a list, which moi copies into a vector when creating the description. Treat the data as immutable.

Use the same item renderer and stable keys for a horizontal strip or a grid.

```scheme
(ui/lazy-row albums (item-key Album-id) (render tile) (item-width 144))
(ui/lazy-grid albums (item-key Album-id) (render tile)
  (item-width 144) (row-height 172) (scroll-to-item index revision))
```

In a grid, `item-width` is the minimum. Columns share the available width equally, with at least one column. When the column count changes the first visible item's key anchors the new row where space permits. Arrow keys move between tiles. Horizontal lists start on the right in RTL. Accessibility page actions follow logical order.

On fixed-size lazy views, `scroll-to-item` takes a zero-based index and a request token. Change the token to repeat a jump. Scrolling animates unless reduced motion is active. The target clamps at the end. Use only one scroll request per viewport.

```scheme
(view/lazy-column 'messages messages message-id
  (fn [item]
    (view/button 'open (message-title item) (list 'open (message-id item))))
  52)
```

The last argument is the row height in logical units, defaulting to 56. The key procedure supplies the row’s root key. Use a unique item ID independent of the current order. Overlapping rows retain their IDs. Rows outside the buffer unmount, so store edits in your model. The row procedure should be pure.

For variable heights, pass `view/estimated-height` and give the row an intrinsic height or use `view/size`. A two-argument renderer receives the item and the available width after padding. [Folio](../examples/folio/folio/view.moi) wraps note previews this way.

```scheme
(view/lazy-column 'notes notes note-id
  (fn [item width] (note-card item width))
  (view/estimated-height 106 locale))
```

Choose an estimate of at least one logical unit, close to the usual row height. Use a stable immutable vector and change the optional revision for external changes such as a new font or language. Width, direction, theme and data replacement already invalidate measurements. The list stores only corrections to the estimate, with logarithmic position lookup. It keeps the first visible item in place when possible and follows the bottom if already there. Replacing the vector may require a key search. The scroll range and thumb refine as rows are measured.

Keep a wrapped record in one keyed row with one accessible action for opening or copying it. For modest tables, put a header and a lazy column together inside a horizontal scroll view. The header stays above the vertical viewport and scrolls sideways with the rows. This still lays out all columns per mounted row. Independently virtualized columns, pinned cells, grid focus and cell semantics belong together in a future table package.

- Drag to scroll. Crossing the drag threshold transfers capture from the pressed control to the innermost matching viewport that can move. A perpendicular gesture can reach an outer viewport. Content follows your finger directly. Faster flicks coast farther, and successive quick flicks in the same direction build speed. Reverse direction or tap to stop the previous momentum. Reduced motion suppresses flings and elastic edges.
- The wheel and trackpad scroll the viewport under the pointer. A wheel notch in a lazy column moves two rows, capped at 144 logical units or seven eighths of the viewport. Whole steps ease into position. Fractional input and reduced motion move immediately. Tab reveals focused controls. Use the arrows, Home, End, Page Up or Page Down to scroll. Android and Linux expose forward and backward scroll actions. The Windows pane’s default action pages forward or back at the end.
- Positions survive reconciliation under a stable key. Wrap a description in `(view/scroll-to offset revision element)` or `(view/scroll-by delta revision element)` to apply a command when it mounts or its revision changes. Increment the revision for each request. Positions clamp to the available range.
- In headless tests, read `(view/scroll-position node)` and `(view/scroll-limit node)`. Use `(view/scroll-to! tree node offset)` or `(view/scroll-by! tree node delta)` on a mounted viewport. Look up the current node again after the visible range changes.
- `view/node-bounds` gives the full, translated rectangle. `view/node-visible-bounds` intersects it with all enclosing scroll viewports. Painting, hit testing and accessibility use the clipped area. Only visible controls, labels and scrollable viewports appear in `view/semantics`.

## Drawing a control in local coordinates

Import `moi/canvas` for drawing. Use a start-aligned stack and `view/at` to position a control. The offset is
relative to its normal layout position. `view/paint-local` moves the drawing
origin to its top left for the duration of the body. The control keeps its
key, hit target, keyboard handling and accessible name.

```scheme
(view/at 16 24 180 44
  (view/paint-local [tree node w h] (view/button 'open title '(open))
    (let [color (case (view/interaction tree node)
                   [(pressed focus hover) #x64d6b3] [else #xffffff])]
      (canvas/label 8 10 16 color (canvas/fit-text title 16 #f (- w 16))))))
```

`view/interaction` returns the dominant state in priority order, `disabled`,
`pressed`, keyboard `focus`, `hover` or `idle`. Use `(view/root-animation tree 'night)`
to sample a channel defined with `view/animate` on the root. Local painting
doesn't clip shadows or strokes. Add a canvas clip when you need one.

`(canvas/fit-text text size font width)` accepts a final optional font weight.
It preserves the full string when it fits, otherwise it removes whole
grapheme clusters and adds an ellipsis. It returns an empty string when
there is no room for the ellipsis. Keep the original text in the model
and in accessible names.

## Headless inspection

Use `(view/make-tree)` for a new independent tree and `(view/reconcile! tree (view model) bounds)` to update it. `(view/nodes tree)` lists nodes in paint order. `(view/semantics tree)` lists labels and controls in reading order. Inspect them with `node-id`, `node-key`, `node-role`, `node-name`, `node-value`, `node-bounds`, `node-enabled?` and `node-selected?`. Disabled containers disable their descendants. The tree owns interaction state. The application owns the values displayed by fields and checkboxes.

## Text boundaries

For read-only content, [multiline labels](views.md#multiline-text) and
[canvas paragraphs](canvas.md#measured-paragraphs) share grapheme-safe
wrapping, alignment and truncation. Text fields keep their editing behavior.

Import `(open moi/text)` to work with user-perceived characters. The functions take Scheme string indices. `grapheme-breaks` returns all boundary indices, including zero and the length. `previous-grapheme` and `next-grapheme` return the adjacent boundary and stop at either end. `text-direction` returns `rtl`, `ltr` or `neutral` based on the first strong character.

```scheme
(import (open moi/text))
(grapheme-breaks "سَ👩🏽‍💻")    ; (0 2 6)
(grapheme-count "سَ👩🏽‍💻")     ; 2
(previous-grapheme "سَ👩🏽‍💻" 6) ; 2
(text-direction "۱. سلام")    ; rtl
```

The tables implement [Unicode 17 extended grapheme boundaries](https://www.unicode.org/reports/tr29/tr29-47.html#Grapheme_Cluster_Boundaries). Regenerate them and the conformance cases with `moi tools unicode`. The [Unicode data notice](../UNICODE-LICENSE.txt) ships in `NOTICES.txt`.

## Controls and editing

For new screens, start with the [named controls](views.md#choose-a-form). The [booking form](controls.md#complete-a-form) shows how fields share a submit event and move focus on validation. The [selection guide](controls.md#choose-and-filter) covers keyboard navigation, inline results and multiple selection.

- `(view/button key name message)` sends the message once on release inside the button, keyboard activation or an accessibility action. Use `(view/selected flag element)` for a selected option and `(view/disabled flag element)` to disable interaction.
- `(view/checkbox key name checked? message)` sends a message on activation. Update the boolean in your model to change the check.
- `(view/field-content leading trailing field)` attaches elements to either side of the editor. Pass `#f` for an unused side. In `ui/field`, use `(leading element)` and `(trailing element)`. Their order follows the layout direction. Use a canvas for a purely decorative icon or a named button for an accessible action. Each side defaults to the theme control width and accepts an explicit `view/size` width. The keyboard, caret and selection share `view/field-text-bounds`. The field keeps its focus ring while a child has keyboard focus. A pointer tap on Clear keeps the active editor focused. See [Editor](../examples/editor.moi) and `controls/search-field`.
- `(view/field key name text on-change)` is a controlled single-line field. The name is its accessible label. The procedure receives the proposed string and returns an event, for example `(lambda (s) (list 'rename s))`. Store the string in your model to accept it. Returning the same model rejects the proposed edit before paint and restores the previous selection and undo history. Composing text stays local until committed.
- `(view/text-area key name text on-change)` adds soft wrapping and line breaks. Enter starts a new line. Ctrl+Enter submits.
- Tab and Shift+Tab traverse enabled controls in tree order and wrap. Enter or Space activates a focused button or checkbox. Removing or disabling the focused element releases focus.

### Text editing

Use the [writing probe](testing.md#mixed-script-editing) to check a host input method. A displayed line keeps the paragraph’s reading direction when it wraps, including a continuation that starts with a number or a different script. Clicking the end of a wrapped line keeps the caret there. An arrow key can cross the wrap without changing the model index. Ctrl+Home and Ctrl+End move to the document edges. Hold Shift to extend the selection.

An input method can send a temporary preview and select part of it. The field underlines the preview and uses the reported caret when placing the input window. Escape cancels an active preview first. The system can also keep candidates entirely inside its keyboard. Only committed text enters the model and undo history. Android uses a small adapter for SDL 3.4 to prevent each intermediate spelling from becoming a separate edit.

For a headless test, send `(compose "かな" 1 1)` to select the second character, then `(text "仮名")` to commit or `(compose "")` to cancel. Offsets count characters from zero in the preview, independently of the committed selection. The shorter `(compose "かな")` places the caret at the end. Use `(key document-start)` and `(key document-end shift)` to select an entire document.

The [editor example](../examples/editor.moi) includes a Persian and Arabic note, a validated email address, a number and a password. Run `.\moi.cmd run examples/editor.moi --target windows` or build it for Android.

```scheme
(view/validation-error (and (not (memv #\@ (string->list address)))
                          "Include @ in the email address")
  (view/input-mode 'email
    (view/on-submit '(send)
      (view/field 'address "Email" address (fn [s] (list 'address s))))))
```

`input-mode` accepts `text`, `number`, `email` or `password` on a single line. Modes request an appropriate keyboard. Validate values in your update procedure, especially after pasting. Use `validation-error` with a nonempty message to display an error, include it in the accessible name and block submission. Pass `#f` to clear it.

Password fields show a bullet per grapheme, disable copy, cut and history, and mask the value in node inspection, accessibility and composition. Your application still owns the original string. Keep it out of logs, persisted drafts and developer snapshots.

| Action | Touch or pointer | Keyboard |
| --- | --- | --- |
| Place or extend a selection | Tap, drag or adjust either handle | Arrows, Home, End and Shift |
| Select a word | Hold for half a second and release | |
| Select all, copy, cut, paste | Use the selection menu | Ctrl+A, Ctrl+C, Ctrl+X, Ctrl+V |
| Undo or redo | Hold to open the menu | Ctrl+Z, Ctrl+Y or Ctrl+Shift+Z |

History belongs to the focused field and resets on blur to another control or an external value replacement. It retains up to 64 edits within a 262,144-character budget in each direction. Accept the proposed value in the next model to preserve it. Put a tall form in a `scroll-view` so the focused field can move above a keyboard.

`(view/direction 'rtl element)` reverses row placement, mirrors horizontal start and end alignment and right-aligns field contents. The setting is inherited. Override it with `'ltr` or restore automatic text alignment with `'auto`. Text shaping and visual cursor positions come from DirectWrite and Android system layouts. The `(moi text)` library provides `text-direction`, `grapheme-breaks`, `grapheme-count`, `previous-grapheme` and `next-grapheme`. Boundaries are Scheme string indices. A composed emoji can occupy several indices.

In headless tests use `(select start end)`, `(place index)`, `(place index shift)`, `(paste "text")` or `(key right shift)`. `(view/selection tree)` returns the ordered start and exclusive end as a pair. `(view/selected-text tree)` returns `#f` for an empty selection or a password. Headless movement uses logical lines and their first strong character. The host also accounts for soft wraps and mixed-direction runs.

## Keyboard commands and focus

Give the same action a visible control and a keyboard binding. In [Folio](../examples/folio/folio/view.moi), **Ctrl+F** or **Command+F** switches to Search and focuses the query. A second request can focus a field that is already mounted. Use `autofocus` for focus on initial mount.

```scheme
(import
  moi
  moi/ui
  moi/view)

(defevent update [query event]
  (on :find []
    => (moi/with-effects query (view/request-focus :query)))
  (on :edit [text] => text)
  (else => query))

(defview page [query]
  (ui/column (options (on-shortcut '(primary f) '(find)))
    (ui/button "Find" (on-click '(find)))
    (ui/field "Search" (key :query) (value query)
      (on-change (fn [text] (list :edit text))))))

(view/run "" update page)
```

For several bindings on one element, use `view/with`. A chord is a quoted list with the key last. The order of modifiers is flexible. Each element accepts one binding per chord.

```scheme
(view/with ([view/on-shortcut '(primary k) '(search)]
            [view/on-shortcut '(primary shift p) '(palette)]
            [view/on-shortcut '(repeat f3) '(next-match)])
  content)
```

- Use `primary` for Command on macOS and Ctrl elsewhere, or `alt` for Alt (Option on macOS). Letters `a` through `z` and digits `0` through `9` need one of these modifiers. Function keys `f1` through `f12` can stand alone. Add `shift` to require Shift. Only bindings with `repeat` accept held-key repeats.
- Matching starts at the focused control and walks outward. Without focus, put the binding on the root. While a modal is open, its content is the active root. Put sheet commands on the content passed to the sheet. No page commands run during dismissal. An inner match consumes the chord even when repeats are disabled. A message of `#f` suppresses a command.
- Fields and IME composition retain input. Tab, Escape, activation and navigation keep their existing behavior. Ctrl+Alt, AltGr and non-Mac Right Alt are excluded. The OS or a native plugin may consume keys first. Keep buttons, labels and accessible actions available. Secondary windows use [window events](windows.md).

`view/request-focus` returns an effect. The last request before the next paint runs once after layout, before keyboard and accessibility updates. This also works when the model stays identical. Give the control a unique explicit key. A missing, disabled, ambiguous or inactive target cannot take focus later. Only mounted items can receive a request. Scroll a virtual list to the row first.

For a tree you manage yourself, `(view/focus-key! tree :query)` tries immediately, reveals the control in its scroll parents and returns a boolean. Headless tests can import `moi/view/tree:tree` and use `tree/focus-key!`. Send `(screen/send! tree '(shortcut primary f))` to exercise routing independently of the host keyboard.

## Pointer gestures and tests

Wrap an element in `(view/gestures handler element)` to receive gesture data. Return an application event or `#f`. A movement of more than eight logical units starts a drag. The original element keeps capture outside its bounds. The handler receives `(drag x y dx dy)` and `(drag-end x y dx dy)` with total displacement. A release after at least half a second produces `(long-press x y)`. A short tap on a custom canvas produces `(tap x y)`. Buttons and checkboxes use their regular activation message for taps. Native cancellation sends `(cancel)`. Removing a captured element drops the capture.

Use [`defevent`](runtime.md#matching-messages) to name the coordinates. For example, [Daybreak](../examples/daybreak/day/sheets.moi) dismisses its sheet on a downward drag. The app chooses the threshold. [Sona](../examples/sona/sona/view.moi) uses `(- x dx)` to keep a drag on its starting side even when it crosses the middle.

```scheme
(defevent dismiss-drag [_ event]
  (on :drag-end [x y dx dy]
    => (and (> dy 48) '(back)))
  (else => #f))

(view/gestures (fn [event] (dismiss-drag #f event)) surface)
```

In tests, `(view/input! tree event)` returns a message or `#f`. Pass `(down x y time)`, `(move x y time)`, `(up x y time)` with seconds, `(hover x y)`, `(cancel)`, `(key tab)`, `(key backtab)`, `(text "…")`, `(compose "…")`, `(focus id)` or `(activate id)`. Inspect `focused`, `hovered`, `pressed`, `composition` and `cursor` on the same tree. Reconcile again after applying a message to the model.

## Multi-touch

Wrap the element that receives the hit. A button or slider inside a panel can be the target itself. A wrapper on its ancestor does not intercept that hit. Choose one mode per element.

**Pinch with one-finger controls.** Use this on an interactive chart, a map or an image. Keep keyboard-accessible zoom and reset controls available too.

```scheme
(defn zoomable [plot]
  (view/on-pinch
    (fn [factor old-x old-y x y]
      (list :zoom factor old-x old-y x y))
    plot))
```

The first finger can tap, scrub or scroll as usual. A second finger on the same target and input device cancels that interaction. Each move gives the distance ratio since the last sample (2 doubles the scale) and the old and new midpoints in local logical units. Keep the point under the old midpoint under the new one. With a one-dimensional plot, use the two X coordinates relative to the plot's data area. Ignore the Y coordinates. When a pair ends, lift both fingers before starting another drag. A trackpad that sends SDL pinch updates uses the mouse position for both centers.

**Independent contacts.** Use this for a drawing surface or several simultaneous controls. A raw handler replaces the element's usual touch action. Mouse and keyboard behavior stay separate.

When every active contact uses a raw handler, the live dispatcher can deliver up to 32 moves before painting. Each handler receives each sample in order. Duplicate pinch notifications from the same touchscreen can arrive between moves without forcing a redraw. Plugins still receive those notifications. A press, release, cancellation or unrelated event ends the batch. Keep stroke history in the model if multiple samples must appear in one frame.

```scheme
(defn drawable [pad]
  (view/on-touch
    (fn [phase id x y] (list :stroke phase id x y))
    pad))
```

Return an application message or `#f`. Store strokes by opaque contact ID from `:down` through `:move` to `:up` or `:cancel`. Capture follows a stable view identity outside the original bounds. Local coordinates can become negative. Focus loss or suspension cancels active contacts. Clear any application-owned strokes when removing or disabling their view, since a removed handler cannot receive further events. The shared host tracks up to 16 active contacts and ignores excess fingers until a fresh down.

The view runners and screenshot replay deliver all cancellation messages. In custom loops, pass the result from `view/input!` or `screen/send!` through `view/input-messages` to get an ordered list. A list-shaped application message stays one message.

## Running a view

Import `moi/view` and use `(view/run initial update view)`. An optional fourth procedure receives the same failure record as `moi/run`. Input processing can report the phase `input`. The [form example](../examples/form.moi) runs with `.\moi.cmd run examples/form.moi --target windows`. The UI uses the responsive canvas and fits the root into the safe area.

A new model builds a new description. Resizing reuses the description and recalculates bounds. Changes to focus, hover, pressed state and composition repaint the current tree. Use immutable models and return the same object for an unchanged model. One primary pointer is captured at a time. Pausing cancels capture, closes the software keyboard and preserves valid focus for resume. The original `moi/run` still receives a tap on pointer down.

## Motion

Use [transitions, springs and scalar animations](motion.md) to move controls or animate a custom painter. The UI runner handles frame timing, interruption and reduced motion.

## Styling

The [design system](themes.md) provides Night, Day and High Contrast. Wrap an element with `(view/themed theme element)` to replace the appearance of an entire branch. `view/type-style` changes its type role. Use `view/surface` for a padded panel.

`(view/paint painter element)` replaces the element's drawing while keeping layout, interaction and semantics. The procedure takes the tree and arranged node. Call `(view/default-paint tree node)` to retain the built-in appearance. `(view/canvas key painter)` adds a decorative drawing with no control role. Use a button with custom paint for an interactive illustration. Painters draw with absolute [canvas coordinates](canvas.md), clipped to the node bounds. Children paint after their parent. Disabled controls draw at half opacity. Provide a visible focus indicator and pressed state in custom control painters.

## Compact controls and local styling

`(view/checkmark key name checked? message)` draws just the check mark and
keeps the checkbox role, name and state. `(view/icon-button key icon name message)`
uses the standard button hit area, focus and activation behavior. The built-in
icons `star`, `plus` and `close` have default names Favorite, Add and Close
when `name` is `#f`. Supply a localized name or pair an SVG asset path with
a required name. Wrap a toggle in `view/selected` to expose its state. Compact
icons keep their full hit area and show a background on selection, keyboard
focus, hover or press.

`(view/typography size weight color label)` accepts a numeric size or type token,
a [font weight](canvas.md), and an RGB value or color token. `primary` resolves
to the theme accent. Pass `#f` for any unchanged value. Use
`(view/corner-radius radius element)` on surfaces or controls with a number
or radius token. Tokens follow the closest theme at layout and paint time.
`(view/keyed id element)` changes the root key without adding a node.

## Accessibility

Use a group when a short heading explains several controls. Keep the heading visible and mark only the duplicate label as decorative. Describe a field’s purpose separately from its current value or validation error.

```scheme
(ui/column (options (gap 8) (semantic-group "Contact"))
  (ui/text "Contact" (decorative #t))
  (ui/field "Email" (value model.email)
    (accessible-description "For receipts")
    (validation-error error)
    (on-change (state/event-fn :edit)))
  (ui/text status (live-region #t)))
```

The [editor](../examples/editor.moi) shows the equivalent `view/semantic-group`, `view/decorative` and `view/accessible-description` wrappers. Groups take a nonempty name on a row, column, stack, inset, surface, wrap or matrix. Controls keep their own actions. Use `accessible-name` for the label itself and `accessible-description` for supplementary help. Only labels and progress indicators can be decorative. A live region requests a polite announcement when an existing label changes. Keep its identity stable as in the [list](../examples/list.moi) and avoid announcing every animation frame.

`view/semantics` returns the visible reading order. `view/node-group`, `view/node-description` and `view/node-live?` inspect the metadata. For parent relationships, import `moi/view/tree` and use `tree/semantic-items`. Each pair contains the node and the ID of its nearest exposed group or scroll viewport, or zero at the root. Inert subtrees and fully clipped nodes are absent. Give lazy rows stable item keys.

Windows exposes [UI Automation](https://learn.microsoft.com/en-us/windows/win32/winauto/uiauto-serversideprovider) alongside the flat MSAA interface. Android uses [virtual accessibility nodes](https://developer.android.com/reference/android/view/accessibility/AccessibilityNodeProvider). Services can activate controls, toggle switches, set slider values, scroll, replace plain field text and select a range. Replacements follow the field’s ordinary change and undo path. The app must apply the change to its model. Passwords offer neither direct replacement nor readable ranges. AT-SPI uses Unicode character offsets. AppKit, UI Automation and Android use UTF-16. The bridge rejects split surrogate pairs and discards stale selections if the text changed. The UI thread checks identity, visibility and enabled state again before dispatch.

Linux AT-SPI and macOS AppKit expose the visible hierarchy experimentally. A group or scroll pane owns its exposed descendants. Moving a keyed child keeps its identity while it remains mounted. A removed row or a control behind a modal stops accepting actions. Reacquire the control after it returns. A changed live label requests one announcement without moving focus. A reader decides when to speak.

Plain fields support whole-value replacement and one logical selection. Linux reports logical lines separated by newlines. Do not rely on glyph rectangles, soft wraps or point-to-character mapping. Desktop sliders use the declared step. AT-SPI exposes forward and backward page actions when available. AppKit exposes page actions on the scroll area. See the [platform tests and manual checks](testing.md#assistive-technology) for scope.

Use Tab and Shift+Tab to traverse enabled controls. Use Enter or Space to activate a focused button. Inside a scrolling list, Page Up, Page Down, Home and End move the viewport and retain keyboard navigation when a row leaves it. A focused editor handles text movement first. Keep background content inert while a dialog, menu or sheet is open. Give it a reachable close action, wire dismissal to Escape or Back and keep the opener’s key stable for focus return. Preserve visible focus, scale text with the system preference and honor high contrast and reduced motion. On Android, allow long forms to scroll above the software keyboard.

## Responsive views and editor actions

Use `(view/inert #t content)` behind a modal sheet. It keeps the original appearance while excluding the subtree from hit testing, focus and the accessibility tree. A single overlay can dim the whole scene. Use `view/disabled` for visibly unavailable controls.

For custom button painters, show the keyboard focus cue when both `(view/focus-visible? tree)` and `(eq? node (view/focused tree))` hold. A pointer press clears the cue. Text fields can still show the cursor whenever they have focus.

Choose one entry point for the root of your application. Each accepts the initial model, update handler, view function and an optional error handler. The choice determines the view's arguments and where moi lays out its root.

| Entry point | View parameters | Root area |
| --- | --- | --- |
| `view/run` | `[model]` | Safe area, with automatic layout |
| `view/run-sized` | `[model safe]` | Safe area, with bounds available for responsive layout |
| `view/run-viewport` | `[model screen safe]` | Entire screen, including space behind system bars |

`view/run-sized` and `view/run-viewport` rebuild the root when the available bounds change, including software keyboard changes. To give a child independent reactive updates, use [`view/memo`](reactive.md#memoized-ui) inside any of these roots.

Use `(view/run-viewport initial update view)` for artwork that extends under the system bars. It calls `(view model viewport safe-area)` and lays out the root across the entire viewport. Both rectangles use logical coordinates. Draw backgrounds and overlays to the edges and keep interactive content clear of cutouts, gesture regions and the keyboard. Painters entirely outside the viewport are skipped.

`(view/system-bars! dark-status? dark-navigation?)` requests dark icons for each true argument. It opts into transparent system bars on Android 11 and later, uses contrasting solid bars on older Android versions and has no effect on Windows. The host ignores repeated requests for the same appearance.

For separate physical edges in logical units, read `(canvas/insets 'system-bars)`, `'cutout`, `'gestures` or `'keyboard`. Each result has `.left`, `.top`, `.right`, `.bottom` and `.supported?` fields. Reads invalidate dependent views even when the safe rectangle stays the same. Android 11 and later report the overlap with the actual SDL surface. Older Android hosts may estimate the keyboard edge. Other unavailable edges are zero. When `.supported?` is false, fall back to the safe rectangle. Combine overlapping edges with `max`. Avoid applying the same edge again inside safe content.

[Reading](../examples/reading.moi) extends its scrollable background through the bottom bar, stops the viewport at the keyboard and leaves enough content padding to reach the last control.

On Android 11 and later, the edge-to-edge host accounts for the keyboard once through the safe area. Android Back can hide the keyboard without clearing the field. Tapping the field again reopens the keyboard. Test this on a dedicated emulator with `moi test --suite ui-android --serial emulator-5584 --expect-keyboard --viewport`.

Wrap a field in `(view/on-submit '(save) field)` to submit with Enter. `(view/autofocus control)` focuses the first newly mounted, enabled control requesting focus. Reconciliation of a surviving control leaves its focus alone.

In an entering sheet or drawer, an explicit request uses the panel's destination to check visibility. Typing can start as soon as the field mounts, including when a service opened the panel. There is no timer to reset focus after Tab or dismissal. Disabled, inert and fully clipped controls remain ineligible.

On the root, `(view/on-back '(close) root)` handles Escape and [Android Back](navigation.md#android-back) while the editor is open. Remove that modifier to restore normal platform behavior. The input method has the first opportunity to hide. In the view tree, Escape or Back cancels active composition, closes the field selection menu or dismisses the focused group before reaching the page action. Each press handles one layer. Keeping a text field focused after the keyboard hides does not by itself trap Android Back at the app root.

A root `(view/on-wheel handler root)` receives a vertical scroll delta, positive for up, and returns a message or #f. A handler that requires three arguments receives `(dy x y)` in viewport coordinates when the pointer location is available.

## Mouse pointers

Use `(pointer-style :grab)` on a UI control or `(view/pointer-style :wait page)` on a background. Shapes are `:pointer`, `:hand`, `:text`, `:grab`, `:wait` and `:unavailable`. Grab uses the platform move cursor. Enabled controls over a waiting background keep their own shape. Styling never blocks a click. Disable an action explicitly to show unavailable. Mouse capture holds its shape. Touch and focus loss clear it.

`view/pointer-shape` reads a mounted tree. A desktop theme may install `(view/pointer-theme! callback)`. It receives a shape or `#f`, a pressed flag and a reduced-motion flag. Return true when handled and false to use the system shape. Pass `#f` to uninstall. Keep cursor work independent of scene rendering.

### Drag sampling

Use `view/on-touch` for drawing strokes and `view/gestures` when the path matters. moi keeps their motion samples in order. Leaving a button cancels the press even within the eight-unit drag threshold.

Once a scroll or slider preview has captured a drag, moi can use the newest position and timestamp from the next 32 queued events. Already cancelled button presses also qualify. The batch stops at a different pointer, window, release, cancellation or unrelated event. It can look past synthetic mouse copies of the same touch. Multiple active fingers and SDL pen input keep their individual samples. A slider's final change still fires once on release.

Android disables redundant touch-generated mouse events by default. When a new sample is already waiting at the end of a poll cycle, the runtime can poll again once for the captured drag before drawing. The normal SDL poll limit stays enabled. See the [release measurements](testing.md#android-drag-latency).
