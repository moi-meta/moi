(library (moi view tree)
  (export (rename (with-modifiers with)) for define-component memo
          forget-components! component-cells make-indicator-painter
          text-area input-mode validation-error direction selection selected-text
          node-input-mode node-error node-multiline? node-direction
          field-hit field-move tree-editor hidden-source? backdrop modal-layer modal-closing? backdrop-level inherit-actions constrain-like
          switch radio slider slider-preview slider-mapping progress-bar choice matrix tooltip active-tooltip placeholder node-range slider-track accessible-name node-accessible-name
          row column stack wrap form popover focus-group list-tile node-tile? divider inset size label button text-button node-text-button? checkbox field canvas spacer
          field-content field-text-bounds focus-within?
          scroll-view lazy-column lazy-row lazy-grid scroll-to-item estimated-height content-padding scroll-indicators scroll-to scroll-by scroll-position scroll-limit
          scroll-to! scroll-by! node-visible-bounds node-ancestor-clip
          tree-revision tree-dragging tracking-position?
          track-pointer local-pointer on-point tracked-pointer
          on-touch on-pinch input-messages contact-input!
          themed type-style surface node-theme node-type node-finish
          keyed typography paragraph node-text-layout corner-radius checkmark icon-button
          node-font-size node-font-weight node-text-color node-radius node-icon
          pointer-style pointer-shape disabled inert selected paint gestures focus-visible? at interaction root-animation clip-children
          presence slide-in slide-out panel-motion panel-state painting-panel?
          make-tree reconcile! nodes semantics semantic-items focused hovered pressed composition cursor
          semantic-group accessible-description decorative live-region
          node-group node-description node-live? horizontal?
          node-id node-key node-role node-name node-value node-bounds
          node-enabled? node-selected? node-painter node-children native-view native-dock native-service node-services native-visible?
          transition enter-from slide shared offset animate animated animation-time marquee make-frame-painter advance! animating? reduced-motion? set-reduced-motion!
          autofocus on-submit on-back on-wheel on-shortcut focus-key! back-message input!)
  (import (chezscheme) (moi private input-batch) (moi private element) (moi private control-metrics) (moi private instrument) (prefix (moi private trace) trace:) (prefix (moi private reactive) r:) (prefix (moi private editor) e:) (prefix (moi text) txt:)
          (prefix (moi layout) l:) (prefix (moi motion) m:) (only (moi private paint-state) frame-origin panel-boundary panel-point panel-box)
          (prefix (moi theme) t:) (prefix (moi private scroll) s:) (prefix (moi private heights) h:)
          (prefix (moi private paragraph) p:) (prefix (moi private motion-lab) lab:))

  ;; A deferred component occupies the same slot as the element it returns.
  ;; The cache belongs to one mounted tree and follows keyed sibling moves.
  (define (memo key inputs build)
    (unless (procedure? build) (error 'memo "expected a build procedure" key))
    (make-element key 'memo (list (cons 'component (cons inputs (keep-owner build)))) '()))
  (define-record-type branch (fields key inputs cell raw options result children))
  (define (component-cell key thunk)
    (r:computed (trace:built 'component thunk) (if (or (string? key) (symbol? key)) key #f)))
  (define (resolve el old)
    (let* ([key (element-key el)]
           [prior (and old (equal? key (branch-key old)) old)]
           [entry (and (eq? (element-kind el) 'memo) (option el 'component #f))]
           [inputs (and entry (car entry))]
           [cell (and entry
                      (or (and prior (equal? inputs (branch-inputs prior)) (branch-cell prior))
                          (component-cell key (cdr entry))))]
           [raw (if cell (r:peek cell) el)]
           [opts (and entry (remp (lambda (p) (eq? (car p) 'component)) (element-options el)))]
           [same (and prior (eq? raw (branch-raw prior)) (equal? opts (branch-options prior)))]
           [previous (and prior (branch-children prior))]
           [children (and (element? raw) (element-dynamic? raw) (make-hashtable equal-hash equal?))])
      (define (child part)
        (if (not (element-dynamic? part)) part
            (let* ([k (element-key part)]
                   [b (resolve part (and previous (hashtable-ref previous k #f)))])
              (hashtable-set! children k b)
              (branch-result b))))
      (unless (element? raw) (error 'memo "expected one UI element" key))
      (let* ([base (if (eq? (element-kind raw) 'memo) (child raw) raw)]
             [parts (if (element-dynamic? base)
                        (map child (element-children base)) (element-children base))]
             [result (cond
                       [(and same (not (eq? (element-kind raw) 'memo))
                             (for-all eq? parts (element-children (branch-result prior))))
                        (branch-result prior)]
                       [(and (null? parts) (not cell)) base]
                       [else (make-element key (element-kind base)
                               (if (pair? opts) (append opts (element-options base)) (element-options base))
                               parts)])])
        (make-branch key inputs cell raw opts result children))))

  (define-syntax with-modifiers
    (syntax-rules ()
      [(_ () el) el]
      [(_ ([modifier arg ...] more ...) el)
       (modifier arg ... (with-modifiers (more ...) el))]))

  (define-syntax for
    (syntax-rules ()
      [(_ (parent arg ...) ([x xs] [y ys] ...) body more ...)
       (apply parent arg ... (map (lambda (x y ...) body more ...) xs ys ...))]))

  ;; A component is a procedure. Its returned element owns the key, with
  ;; no extra wrapper node or implicit state. Only omitted defaults run.
  (define-syntax define-component
    (lambda (form)
      (syntax-case form ()
        [(_ (name arg ...) body more ...)
         (identifier? #'name)
         (let loop ([args (syntax->list #'(arg ...))] [params '()] [clauses '()])
           (with-syntax ([(param ...) (reverse params)] [(clause ...) (reverse clauses)])
             (if (null? args)
                 #'(define-owner name
                     (rec invoke
                       (case-lambda
                         clause ...
                         [(param ...)
                          (let ([result (with-owner name (let () body more ...))])
                            (unless (element? result)
                              (assertion-violation 'name "expected a UI element" result))
                            result)])))
                 (syntax-case (car args) ()
                   [id (and (identifier? #'id) (null? clauses))
                    (loop (cdr args) (cons #'id params) clauses)]
                   [(id default) (identifier? #'id)
                    (loop (cdr args) (cons #'id params)
                          (cons #'[(param ...) (invoke param ... default)] clauses))]
                   [_ (syntax-violation 'define-component
                        "expected required arguments followed by [argument default] pairs"
                        form (car args))]))))])))

  (define (size w h el) (with (with el 'width w) 'height h))
  (define (keyed key el)
    (unless (or (string? key) (symbol? key) (and (integer? key) (exact? key)))
      (error 'keyed "expected a string, symbol or exact integer" key))
    (make-element key (element-kind el) (element-options el) (element-children el)))
  (define (pointer-style name el)
    (unless (memq name '(pointer hand text wait grab unavailable))
      (error 'pointer-style "unknown cursor" name))
    (with el 'pointer-style name))
  (define (disabled flag el) (with el 'disabled flag))
  (define (inert flag el) (with el 'inert (and flag #t)))
  (define (clip-children el) (with el 'clip-children #t))
  (define (selected flag el) (with el 'selected flag))
  (define-painter (paint painter el) painter #f (with el 'paint painter))
  (define (gestures handler el) (with el 'gestures handler))
  (define (contact-handler kind other arity handler el)
    (unless (and (procedure? handler) (logbit? arity (procedure-arity-mask handler))
                 (not (option el other #f)))
      (error kind "expected a compatible handler and a single touch mode" arity))
    (with el kind handler))
  (define (on-touch handler el) (contact-handler 'on-touch 'on-pinch 4 handler el))
  (define (on-pinch handler el) (contact-handler 'on-pinch 'on-touch 5 handler el))
  (define (track-pointer el) (with el 'track-pointer #t))
  (define (on-point handler el)
    (unless (procedure? handler) (error 'on-point "expected a callback" handler))
    (with el 'on-point handler))
  (define (autofocus el) (with el 'autofocus #t))
  (define (on-submit message el) (with el 'submit message))
  (define (on-back message el) (with el 'back message))
  (define (on-wheel proc el) (with el 'wheel proc))
  ;; The same spelling works in a binding and in a recorded input event.
  ;; Normalize modifier order once. Repeat is policy, not a second binding.
  (define (chord-key chord)
    (define (invalid) (error 'on-shortcut "expected primary or alt with a letter or digit, or f1 to f12, with optional shift and repeat" chord))
    (unless (and (list? chord) (pair? chord) (<= (length chord) 4)) (invalid))
    (let loop ([xs chord] [bits 0])
      (let ([x (car xs)])
        (if (pair? (cdr xs))
            (let ([flag (case x [(primary) 1] [(alt) 2] [(shift) 4] [(repeat) 8] [else (invalid)])])
              (when (or (not (zero? (fxand flag bits))) (= 3 (fxand 3 (fxior bits flag)))) (invalid))
              (loop (cdr xs) (fxior bits flag)))
            (begin
              (unless (or (memq x '(f1 f2 f3 f4 f5 f6 f7 f8 f9 f10 f11 f12))
                          (and (positive? (fxand bits 3))
                               (or (and (fixnum? x) (<= 0 x 9))
                                   (and (symbol? x)
                                        (let ([s (symbol->string x)])
                                          (and (= 1 (string-length s)) (char<=? #\a (string-ref s 0) #\z)))))))
                (invalid))
              (cons x (fxand 7 bits)))))))
  (define (on-shortcut chord message el)
    (let ([key (chord-key chord)] [bindings (option el 'shortcuts '())])
      (when (assoc key bindings) (error 'on-shortcut "duplicate shortcut on this element" chord))
      (with el 'shortcuts (cons (list key (and (memq 'repeat chord) #t) message) bindings))))
  (define (constrain-like child el)
    (size (option child 'width #f) (option child 'height #f) el))
  (define (inherit-actions base el)
    (let ([bindings (and (not (option base 'disabled #f)) (not (option base 'inert #f))
                         (let ([own (option base 'shortcuts #f)]
                               [inherited (option base 'inherited-shortcuts #f)])
                           (if (and own inherited) (append own inherited) (or own inherited))))])
      (fold-left (lambda (page option-key)
                   (let ([v (option base option-key #f)]) (if v (with page option-key v) page)))
                 (if bindings (with el 'inherited-shortcuts bindings) el) '(back wheel))))
  (define (root-option tree key)
    (and (tree-root tree) (option (node-el (tree-root tree)) key #f)))
  (define (group-dismiss tree)
    (let ([n (focused tree)])
      (and (available? n)
           (let ([group (navigation-group tree n)])
             (and group (cdr (option (node-el group) 'navigation #f)))))))
  (define (back-message tree)
    (and (not (modal-closing? tree)) (or (group-dismiss tree) (root-option tree 'back))))
  (define (themed theme el)
    (unless (t:theme? theme) (error 'themed "expected a theme" theme))
    (with el 'theme theme))
  (define (type-style name el)
    (t:type-size t:night name)
    (with el 'type name))
  ;; Keep overrides on the element. Resolve tokens against the inherited
  ;; theme during layout and painting, including after a theme switch.
  (define (typography size weight color el)
    (when size
      (if (symbol? size) (t:type-size t:night size)
          (unless (and (finite-real? size) (<= 1 size 1024))
            (error 'typography "invalid font size" size))))
    (unless (memq weight '(#f normal medium semibold bold))
      (error 'typography "unknown font weight" weight))
    (when color
      (unless (or (eq? color 'primary) (and (fixnum? color) (<= 0 color #xffffff)))
        (t:color t:night color)))
    (let* ([el (if size (with el 'font-size size) el)]
           [el (if weight (with el 'font-weight weight) el)])
      (if color (with el 'text-color color) el)))
  (define paragraph
    (case-lambda
      [(el) (paragraph 'word el)]
      [(wrap el) (paragraph wrap #f 1.5 'start 'ellipsis el)]
      [(wrap max-lines line-height align overflow el)
       (unless (eq? (element-kind el) 'label) (error 'paragraph "expected a label"))
       (with el 'paragraph (p:style wrap max-lines line-height align overflow))]))
  (define (corner-radius radius el)
    (if (symbol? radius) (t:radius t:night radius)
        (unless (and (finite-real? radius) (>= radius 0))
          (error 'corner-radius "invalid radius" radius)))
    (with el 'radius radius))
  (define-control (surface key finish padding child)
    (unless (memq finish '(solid glass)) (error 'surface "expected solid or glass" finish))
    (with (group key 'surface (list padding) (list child)) 'finish finish))
  (define (check-curve who curve)
    (cond [(symbol? curve) (t:motion t:night curve)]
          [(and curve (not (m:curve? curve))) (error who "expected a motion token, curve or #f" curve)]))
  (define (resolve-curve theme curve)
    (if (symbol? curve) (t:motion theme curve) curve))
  (define (transition curve el)
    (check-curve 'transition curve)
    (with el 'transition curve))
  (define (enter-from dx dy curve el)
    (unless (and (real? dx) (finite? dx) (real? dy) (finite? dy))
      (error 'enter-from "expected finite coordinates" dx dy))
    (with (transition curve el) 'entry (cons dx dy)))
  ;; The same keyed child owns the geometry on both paths. A hidden first
  ;; mount has no entry animation, and closing drops input immediately.
  (define-syntax slide
    (lambda (form)
      (syntax-case form ()
        [(_ visible? [x y entering] [off-x off-y leaving] child)
         #'(let* ([shown visible?] [left x] [top y] [hidden-x off-x] [hidden-y off-y]
                  [curve (if shown entering leaving)] [el child])
             (unless (for-all (lambda (n) (and (real? n) (finite? n)))
                              (list left top hidden-x hidden-y))
               (error 'slide "expected finite coordinates"))
             (with (if shown
                       (enter-from (- hidden-x left) (- hidden-y top) curve (offset left top el))
                       (inert #t (transition curve (offset hidden-x hidden-y el))))
                   'slide (if shown 'open 'closed)))]
        [_ (syntax-violation 'slide "expected visible? [x y enter-curve] [x y exit-curve] element" form)])))
  (define-record-type edge-motion (fields kind edge curve))
  (define (edge-spec who edge curve)
    (unless (memq edge '(top right bottom left))
      (error who "expected top, right, bottom or left" edge))
    (check-curve who curve)
    (make-edge-motion who edge curve))
  (define (slide-in edge curve) (edge-spec 'slide-in edge curve))
  (define (slide-out edge curve) (edge-spec 'slide-out edge curve))
  (define-syntax presence
    (syntax-rules ()
      [(_ key visible? entering leaving child)
       (let* ([id key] [open? visible?] [enter entering] [exit leaving])
         (make-presence id enter exit (and open? child)))]))
  (define (make-presence key enter exit child)
    (unless (and (edge-motion? enter) (eq? (edge-motion-kind enter) 'slide-in)
                 (edge-motion? exit) (eq? (edge-motion-kind exit) 'slide-out))
      (error 'presence "expected slide-in and slide-out"))
    (with (group key 'stack '(left start) (if child (list child) '()))
          'presence (cons enter exit)))
  (define (shared key el)
    (unless (or (string? key) (symbol? key) (fixnum? key))
      (error 'shared "expected a string, symbol or integer identity" key))
    (with el 'shared key))
  (define (offset dx dy el) (with el 'offset (cons dx dy)))
  (define at
    (case-lambda
      [(box el) (at (l:x box) (l:y box) (l:width box) (l:height box) el)]
      [(x y width height el) (offset x y (size width height el))]))
  ;; A single progress track preserves the pivot, relative placement and
  ;; phase of all children, even when a transition is reversed mid-frame.
  (define panel-track (gensym "panel"))
  (define (panel-motion shown? opacity scale radians curve el)
    (unless (and (boolean? shown?) (for-all finite-real? (list opacity scale radians))
                 (<= 0 opacity 1) (> scale 0))
      (error 'panel-motion "expected visibility, opacity in [0,1], positive scale and finite radians"))
    (with (animate panel-track (if shown? 1 0) curve el)
          'panel-effect (vector opacity scale radians)))
  (define (animate name goal curve el)
    (check-curve 'animate curve)
    (unless (symbol? name) (error 'animate "expected a channel name" name))
    (let ([channels (option el 'channels '())])
      (when (assq name channels) (error 'animate "duplicate channel" name))
      (with el 'channels (cons (list name goal curve) channels))))
  (define (group key role args children)
    (make-element key role (list (cons 'args args)) children))
  (define-control (row key gap align . children) (group key 'row (list gap align) children))
  (define-control (column key gap align . children) (group key 'column (list gap align) children))
  (define-control (wrap key gap item-width . children)
    (unless (and (length-value? item-width) (positive? item-width))
      (error 'wrap "expected a positive default item width" item-width))
    (group key 'wrap (list gap item-width) children))
  (define-control (matrix key columns gap children)
    (group key 'matrix (list columns gap) children))
  (define-control (stack key horizontal vertical . children)
    (group key 'stack (list horizontal vertical) children))
  (define-control (inset key padding child) (group key 'inset (list padding) (list child)))
  (define (leaf key role name value action)
    (unless (and (string? name) (or (memq role '(canvas spacer backdrop skeleton)) (> (string-length name) 0)))
      (error role "expected a nonempty accessible name" name))
    (make-element key role
      (list (cons 'name name) (cons 'value value) (cons 'action action)) '()))
  (define-control (backdrop key dim?) (leaf key 'backdrop "" dim? #f))
  (define (platform-element key provider settings dock?)
    (unless (and (string? provider) (positive? (string-length provider)) (string? settings)
                 (<= (string-length provider) 128) (<= (string-length settings) 8192))
      (error 'native-view "expected provider and settings strings" key))
    (keyed key (make-element key 'native-view (list (cons 'value (list provider settings dock?))) '())))
  ;; A service is metadata on an existing owner, never a layout child.
  (define (native-service key provider settings owner)
    (unless (and (or (string? key) (symbol? key) (and (integer? key) (exact? key)))
                 (string? provider) (<= 1 (string-length provider) 128)
                 (string? settings) (<= (string-length settings) 8192))
      (error 'native-service "expected a key, provider and settings" key))
    (with owner 'services (cons (list key provider settings) (option owner 'services '()))))
  (define (node-services n) (option (node-el n) 'services '()))
  (define-control (native-view key provider settings)
    (platform-element key provider settings #f))
  (define-control (native-dock key provider settings)
    (size 0 0 (platform-element key provider settings #t)))
  (define-control (label key name) (leaf key 'label name #f #f))
  (define-control (button key name message) (leaf key 'button name #f message))
  ;; A tile stays one button in the keyboard and accessibility trees.
  (define-control (list-tile key title detail message)
    (unless (or (not detail) (string? detail))
      (error 'list-tile "expected supporting text or #f" detail))
    (with (leaf key 'button title detail message) 'tile #t))
  (define-control (divider key axis)
    (let ([line (make-element key 'divider '() '())])
      (case axis
        [(horizontal) (size #f 1 line)]
        [(vertical) (size 1 #f line)]
        [else (error 'divider "expected horizontal or vertical" axis)])))
  (define (node-tile? n) (option (node-el n) 'tile #f))
  (define-control (text-button key name message)
    (with (button key name message) 'text-button #t))
  (define (node-text-button? n) (option (node-el n) 'text-button #f))
  (define-control (checkbox key name checked? message)
    (unless (boolean? checked?) (error 'checkbox "expected a boolean" checked?))
    (leaf key 'checkbox name checked? message))
  (define-control (checkmark key name checked? message)
    (with (checkbox key name checked? message) 'icon 'check))
  (define-control (icon-button key icon name message)
    (unless (or (memq icon '(star plus close)) (and (string? icon) (positive? (string-length icon))))
      (error 'icon-button "expected star, plus, close or an SVG asset" icon))
    (let ([label (or name (case icon
                            [(star) "Favorite"] [(plus) "Add"] [(close) "Close"]
                            [else (error 'icon-button "supply an accessible name for an asset" icon)]))])
      (with (button key label message) 'icon icon)))
  (define-control (switch key name checked? message)
    (unless (boolean? checked?) (error 'switch "expected a boolean" checked?))
    (animate 'toggle (if checked? 1 0) (m:tween .16 'ease-out)
      (leaf key 'switch name checked? message)))
  (define-control radio
    (case-lambda
      [(key name checked? message) (radio key name checked? message #f)]
      [(key name checked? message group)
       (unless (boolean? checked?) (error 'radio "expected a boolean" checked?))
       (with (leaf key 'radio name checked? message) 'radio-group group)]))
  (define-control (choice key name text expanded? message)
    (unless (and (string? text) (boolean? expanded?))
      (error 'choice "expected a value label and expanded flag"))
    (selected expanded? (leaf key 'choice name text message)))
  (define (finite-real? x) (and (real? x) (finite? (inexact x))))
  (define-control (slider key name value low high step change)
    (unless (and (for-all finite-real? (list value low high step))
                 (< low high) (<= low value high) (positive? step) (procedure? change))
      (error 'slider "expected a finite value within the range, positive step and change procedure"))
    (with (leaf key 'slider name value change) 'range (list low high step)))
  ;; A custom-painted track can map irregular stops to accessible,
  ;; uniform keyboard ticks. Input is local just like on-point.
  (define (slider-mapping locate el)
    (unless (and (procedure? locate) (eq? (element-kind el) 'slider))
      (error 'slider-mapping "expected a locator and a slider"))
    (with el 'slider-mapping locate))
  (define (slider-preview preview el)
    (unless (and (procedure? preview) (eq? (element-kind el) 'slider))
      (error 'slider-preview "expected a preview callback and a slider"))
    (with el 'preview preview))
  (define-control (progress-bar key name fraction)
    (unless (and (finite-real? fraction) (<= 0 fraction 1))
      (error 'progress-bar "expected a fraction between zero and one" fraction))
    (with (leaf key 'progress name fraction #f) 'range '(0 1 0)))
  (define (accessible-name name el)
    (unless (and (string? name) (positive? (string-length name)))
      (error 'accessible-name "expected a nonempty name"))
    (with el 'accessible-name name))
  (define (semantic-group name el)
    (unless (and (string? name) (positive? (string-length name))
                 (memq (element-kind el) '(row column stack inset surface wrap matrix)))
      (error 'semantic-group "expected a nonempty name and a layout container" name))
    (with el 'semantic-group name))
  (define (accessible-description description el)
    (unless (and (string? description) (positive? (string-length description)))
      (error 'accessible-description "expected a nonempty description" description))
    (with el 'description description))
  (define (decorative flag el)
    (unless (and (boolean? flag) (memq (element-kind el) '(label progress)))
      (error 'decorative "expected a boolean and a label or progress indicator"))
    (with el 'decorative flag))
  (define (live-region flag el)
    (unless (and (boolean? flag) (eq? (element-kind el) 'label))
      (error 'live-region "expected a boolean and a label"))
    (with el 'live-region flag))
  (define (node-group n) (option (node-el n) 'semantic-group #f))
  (define (node-description n) (option (node-el n) 'description #f))
  (define (node-live? n) (option (node-el n) 'live-region #f))
  (define (tooltip hint el)
    (unless (and (string? hint) (positive? (string-length hint)))
      (error 'tooltip "expected a nonempty hint"))
    (with el 'tooltip hint))
  (define (node-hint n) (option (node-el n) 'tooltip #f))
  (define (node-accessible-name n)
    (let ([name (option (node-el n) 'accessible-name (or (node-group n) (node-name n)))])
      (if (node-hint n) (string-append name ". " (node-hint n)) name)))
  (define-control (placeholder key) (leaf key 'skeleton "" #f #f))
  (define (node-range n) (option (node-el n) 'range #f))
  (define (slider-track n)
    (let* ([b (node-bounds n)] [inset (min 16 (/ (l:width b) 2))])
      (l:bounds (+ (l:x b) inset) (+ (l:y b) (* (l:height b) .7) -2)
                (- (l:width b) (* 2 inset)) 4)))
  (define-control (field key name text on-change)
    (unless (and (string? text) (procedure? on-change))
      (error 'field "expected text and a message constructor"))
    (leaf key 'field name text on-change))
  (define (field-content leading trailing el)
    (define (slot key child)
      (and child (clip-children (stack key 'center 'center child))))
    (unless (and (eq? (element-kind el) 'field)
                 (or (not leading) (element? leading)) (or (not trailing) (element? trailing)))
      (error 'field-content "expected leading and trailing elements or #f and a field"))
    (make-element (element-key el) 'field (element-options el)
      (filter values (list (slot 'leading leading) (slot 'trailing trailing)))))
  (define-control (text-area key name text on-change)
    (with (field key name text on-change) 'multiline #t))
  (define (input-mode mode el)
    (unless (and (eq? (element-kind el) 'field) (memq mode '(text password number email))
                 (or (not (option el 'multiline #f)) (eq? mode 'text)))
      (error 'input-mode "expected a field and a compatible input mode" mode))
    (with el 'input-mode mode))
  (define (validation-error message el)
    (unless (and (eq? (element-kind el) 'field)
                 (or (not message) (and (string? message) (positive? (string-length message)))))
      (error 'validation-error "expected a field and a nonempty error message or #f"))
    (with el 'error message))
  (define (direction value el)
    (unless (memq value '(ltr rtl auto)) (error 'direction "expected ltr, rtl or auto" value))
    (with el 'direction value))
  (define (node-input-mode n) (option (node-el n) 'input-mode 'text))
  (define (node-error n) (option (node-el n) 'error #f))
  (define (node-multiline? n) (option (node-el n) 'multiline #f))
  (define-painter (canvas key painter) painter #t (with (leaf key 'canvas "" #f #f) 'paint painter))
  (define-control (spacer key) (leaf key 'spacer "" #f #f))

  (define (length-value? v) (and (real? v) (finite? (inexact v)) (>= v 0)))
  (define-control scroll-view
    (case-lambda
      [(key content) (scroll-view key 'vertical content)]
      [(key axis content)
       (unless (and (memq axis '(horizontal vertical)) (element? content))
         (error 'scroll-view "expected an axis and one child"))
       (with (group key 'scroll '() (list content)) 'axis axis)]))

  ;; Fixed extents give constant-time jumps. Building a new description
  ;; indexes a list once. A vector is already indexed, even for large data.
  (define-record-type estimate (fields height revision))
  (define estimated-height
    (case-lambda
      [(height) (estimated-height height #f)]
      [(height revision)
       (unless (and (length-value? height) (>= height 1))
         (error 'estimated-height "expected a positive height of at least one unit"))
       (make-estimate height revision)]))
  (define-record-type source (fields items key render extent measure wide?))
  (define-control lazy-column
    (case-lambda
      [(key items key-of render) (lazy-column key items key-of render 56)]
      [(key items key-of render extent)
       (unless (and (or (vector? items) (list? items)) (procedure? key-of)
                    (procedure? render) (or (estimate? extent) (and (length-value? extent) (positive? extent))))
         (error 'lazy-column "expected items, key and row procedures and a positive row height"))
       (with (group key 'lazy-column '() '()) 'source
         (make-source (if (vector? items) items (list->vector items)) key-of (keep-owner render)
                      (if (estimate? extent) (estimate-height extent) extent)
                      (and (estimate? extent) extent)
                      (and (estimate? extent) (logbit? 2 (procedure-arity-mask render))
                           (not (logbit? 1 (procedure-arity-mask render))))))]))
  (define (fixed-source kind key items key-of render size)
    (unless (and (length-value? size) (> size 0) (or (vector? items) (list? items))
                 (procedure? key-of) (procedure? render))
      (error kind "expected items, key and render procedures and a positive fixed extent"))
    (with (group key kind '() '()) 'source
      (make-source (if (vector? items) items (list->vector items)) key-of (keep-owner render) size #f #f)))
  (define-control lazy-row
    (lambda (key items key-of render width)
      (with (fixed-source 'lazy-row key items key-of render width) 'axis 'horizontal)))
  (define-control lazy-grid
    (lambda (key items key-of render minimum height)
      (unless (and (length-value? minimum) (> minimum 0))
        (error 'lazy-grid "expected a positive minimum column width"))
      (with (fixed-source 'lazy-grid key items key-of render height) 'minimum minimum)))
  ;; Apply errors after memo expansion and before measuring the scroll lane.
  ;; Nested forms own their fields. Preserve unchanged subtrees.
  (define (form key content errors attempt pending? submit)
    (unless (and (boolean? pending?) (list? errors))
      (error 'form "expected an error association list and boolean pending flag"))
    (let ([messages (make-hashtable equal-hash equal?)])
      (for-each
        (lambda (entry)
          (unless (and (pair? entry) (string? (cdr entry)) (positive? (string-length (cdr entry)))
                       (not (hashtable-contains? messages (car entry))))
            (error 'form "expected unique (key . nonempty-message) errors" entry))
          (hashtable-set! messages (car entry) (cdr entry)))
        errors)
      (with (scroll-view key content) 'form (vector attempt pending? messages submit))))
  (define (form-content el spec)
    (define (visit el)
      (let ([parts (element-children el)])
        (cond
          [(option el 'form #f) el]
          [(eq? (element-kind el) 'field)
           (let* ([error (hashtable-ref (vector-ref spec 2) (element-key el) #f)]
                  [field (if error (validation-error error el) el)]
                  [submit (vector-ref spec 3)])
             (if (and submit (not (option el 'multiline #f)) (not (assq 'submit (element-options el))))
                 (with (on-submit submit field) 'form-submit #t) field))]
          [(null? parts) el]
          [else
           (let ([next (map visit parts)])
             (if (for-all eq? next parts) el
                 (make-element (element-key el) (element-kind el) (element-options el) next)))])))
    (make-element (element-key el) (element-kind el) (element-options el)
      (map visit (element-children el))))
  (define (focus-group mode dismiss el)
    (unless (memq mode '(select navigate suggest))
      (error 'focus-group "expected select, navigate or suggest" mode))
    (with el 'navigation (cons mode dismiss)))
  (define (request who amount token el)
    (unless (and (memq (element-kind el) '(scroll lazy-column lazy-row lazy-grid))
                 (real? amount) (finite? (inexact amount)))
      (error who "expected a finite offset and a scrollable element"))
    (with el 'request (list who amount token)))
  (define (scroll-to amount token el) (request 'scroll-to amount token el))
  (define (scroll-by amount token el) (request 'scroll-by amount token el))
  (define (scroll-to-item i token el)
    (let ([src (option el 'source #f)])
      (unless (and src (not (source-measure src)) (fixnum? i) (<= 0 i))
        (error 'scroll-to-item "expected a nonnegative index and a fixed-extent lazy viewport" i))
      (request 'scroll-to-item i token el)))

  (define-record-type node
    (fields id el destination enabled? inert? (mutable children) curve theme
            (mutable raw) (mutable geometry) (mutable channels)
            parents lane window direction frame clip indicator index panel-parent effect))
  (define (horizontal? n) (eq? 'horizontal (option (node-el n) 'axis #f)))
  (define (reverse-row? n) (and (eq? (node-role n) 'lazy-row) (eq? (node-direction n) 'rtl)))
  (define (logical-delta n d) (if (reverse-row? n) (- d) d))
  (define (scroll-position n) (s:position (node-lane n)))
  (define (scroll-limit n) (s:limit (node-lane n)))
  (define (scrollable? n) (and (node-lane n) (positive? (scroll-limit n))))
  (define (span b horizontal?) ((if horizontal? l:width l:height) b))
  (define (origin b horizontal?) ((if horizontal? l:x l:y) b))
  ;; A slide owns a local coordinate system. Resolve its current origin
  ;; at sample time, including nested slides. Scroll offsets are applied
  ;; separately, once per viewport, even if a slide is inside a list.
  (define (frame-shift box frame sign)
    (if (not frame) box
        (let loop ([p frame] [x (l:x box)] [y (l:y box)])
          (if p
              (let ([b (lab:bounds p (node-raw p))])
                (loop (node-frame p) (+ x (* sign (l:x b))) (+ y (* sign (l:y b)))))
              (l:bounds x y (l:width box) (l:height box))))))
  (define (layout-box n)
    (let ([box (frame-shift (lab:bounds n (node-raw n)) (node-frame n) 1)])
      (if (null? (node-parents n)) box
          (let loop ([parents (node-parents n)] [x (l:x box)] [y (l:y box)])
            (if (null? parents)
                (if (and (= x (l:x box)) (= y (l:y box))) box
                    (l:bounds x y (l:width box) (l:height box)))
                (let* ([p (car parents)] [d (logical-delta p (scroll-position p))])
                  (if (horizontal? p)
                      (loop (cdr parents) (- x d) y)
                      (loop (cdr parents) x (- y d)))))))))
  (define painting-panel? (make-parameter #f))
  (define (panel-state n)
    (and (node-effect n)
         (let* ([e (node-effect n)] [b (layout-box n)]
                [p (- 1 (animated n panel-track))])
           (and (not (zero? p))
             (list (l:clamp (+ 1 (* p (- (vector-ref e 0) 1))) 0 1)
                   (max .0001 (+ 1 (* p (- (vector-ref e 1) 1))))
                   (* p (vector-ref e 2)) (+ (l:x b) (/ (l:width b) 2))
                   (+ (l:y b) (/ (l:height b) 2)))))))
  (define (owner-panel n) (if (node-effect n) n (node-panel-parent n)))
  (define (unproject n x y)
    (let loop ([owner (and n (owner-panel n))])
      (if owner
          (let ([p (loop (node-panel-parent owner))] [state (panel-state owner)])
            (if state (panel-point state (car p) (cdr p) #t) p))
          (cons x y))))
  (define (node-bounds n)
    (let loop ([box (layout-box n)] [owner (and (not (painting-panel?)) (owner-panel n))])
      (if (not owner) box
          (let ([state (panel-state owner)] [parent (node-panel-parent owner)])
            (if (not state) (loop box parent)
                (loop (panel-box state box) parent))))))
  (define (inside-node? n x y)
    (define (inside? item)
      (if (owner-panel item)
          (let ([pt (unproject item x y)])
            (l:contains? (layout-box item) (car pt) (cdr pt)))
          (l:contains? (layout-box item) x y)))
    (if (not (owner-panel n)) (l:contains? (node-visible-bounds n) x y)
        (and (inside? n) (for-all inside? (node-parents n))
             (let loop ([clip (node-clip n)])
               (or (not clip) (and (inside? clip) (loop (node-clip clip))))))))
  (define (intersect a b)
    (define (size horizontal?)
      (let ([x (origin a horizontal?)] [y (origin b horizontal?)])
        ;; Fractional DPI can put an exact row boundary a few ulps past
        ;; the viewport. Never round this sliver up to a whole native pixel.
        (let ([extent (- (min (+ x (span a horizontal?)) (+ y (span b horizontal?))) (max x y))])
          (if (< extent 1e-7) 0 extent))))
    ;; Reuse the immutable rectangle for fully contained rows. Keep
    ;; slivers on the precision-sensitive path above.
    (if (and (>= (l:width a) 1e-7) (>= (l:height a) 1e-7)
             (>= (l:x a) (l:x b)) (>= (l:y a) (l:y b))
             (<= (+ (l:x a) (l:width a)) (+ (l:x b) (l:width b)))
             (<= (+ (l:y a) (l:height a)) (+ (l:y b) (l:height b))))
        a
        (l:bounds (max (l:x a) (l:x b)) (max (l:y a) (l:y b)) (size #t) (size #f))))
  ;; Apply clips outside a panel once, in the parent's coordinate system.
  ;; The subtree only needs its own clips when painting onto the layer.
  (define (clip-ancestors n box bounds-of)
    (define boundary (panel-boundary))
    (define (limit b p)
      (if b (intersect b (bounds-of p)) (bounds-of p)))
    (let parents ([b box] [ps (node-parents n)])
      (if (or (null? ps) (and boundary (eq? ps (node-parents boundary))))
          (let clips ([box b] [clip (node-clip n)])
            (if (or (not clip) (and boundary (eq? clip (node-clip boundary)))) box
                (clips (limit box clip) (node-clip clip))))
          (parents (limit b (car ps)) (cdr ps)))))
  (define (node-ancestor-clip n) (clip-ancestors n #f node-bounds))
  (define (node-visible-bounds n) (clip-ancestors n (node-bounds n) node-bounds))
  (define (visible? n)
    (let ([b (node-visible-bounds n)]) (and (positive? (l:width b)) (positive? (l:height b)))))
  ;; A service can open a sheet and deliver text before the first tick.
  ;; Check an explicit request once, using the entering panel's destination
  ;; for it and its inner clips. Keep scroll offsets and outer clips intact.
  (define (autofocus-visible? n)
    (define (at-entry item)
      (let loop ([b (node-bounds item)] [p (node-frame item)])
        (cond
          [(not p) b]
          [(and (node-geometry p) (option (node-el p) 'modal-source #f)
                (eq? (option (node-el p) 'slide #f) 'open))
           (let ([to (node-destination p)] [from (node-raw p)])
             (loop (l:bounds (+ (l:x b) (- (l:x to) (l:x from)))
                             (+ (l:y b) (- (l:y to) (l:y from)))
                             (l:width b) (l:height b))
                   (node-frame p)))]
          [else (loop b (node-frame p))])))
    (let ([b (clip-ancestors n (at-entry n) at-entry)])
      (and (positive? (l:width b)) (positive? (l:height b)))))
  (define (animated n name)
    (let ([entry (assq name (node-channels n))])
      (unless entry (error 'animated "unknown channel" name))
      (lab:channel n name (m:value (cdr entry)))))
  (define (backdrop-level n)
    (if (assq 'dimming (node-channels n)) (l:clamp (animated n 'dimming) 0 1) 1))
  (define (root-animation tree name)
    (unless (tree-root tree) (error 'root-animation "empty tree" name))
    (animated (tree-root tree) name))
  (define (element-type el)
    (option el 'type (if (eq? (element-kind el) 'label) 'body 'control)))
  (define (node-type n) (element-type (node-el n)))
  (define (element-font-size el theme)
    (let ([v (option el 'font-size (element-type el))])
      (if (symbol? v) (t:type-size theme v) v)))
  (define (node-font-size n) (element-font-size (node-el n) (node-theme n)))
  (define (label-layout el theme width)
    (let ([style (option el 'paragraph #f)])
      (and style
           (p:prepare (option el 'name "") width (element-font-size el theme)
                      (t:font theme) (option el 'font-weight 'normal) style))))
  (define (node-text-layout n)
    (label-layout (node-el n) (node-theme n) (l:width (node-bounds n))))
  (define (node-font-weight n) (option (node-el n) 'font-weight 'normal))
  (define (node-text-color n)
    (let ([v (option (node-el n) 'text-color (if (eq? (node-type n) 'caption) 'muted 'text))])
      (if (symbol? v) (t:color (node-theme n) (if (eq? v 'primary) 'accent v)) v)))
  (define (node-radius n)
    (let ([v (option (node-el n) 'radius (if (eq? (node-role n) 'surface) 'panel 'control))])
      (if (symbol? v) (t:radius (node-theme n) v) v)))
  (define (node-icon n) (option (node-el n) 'icon #f))
  (define (node-finish n) (option (node-el n) 'finish #f))
  (define (node-key n) (element-key (node-el n)))
  (define (node-role n) (element-kind (node-el n)))
  (define (node-name n) (option (node-el n) 'name ""))
  (define (raw-value n) (option (node-el n) 'value #f))
  (define (node-value n)
    (let ([v (raw-value n)])
      (if (eq? (node-input-mode n) 'password)
          (make-string (txt:grapheme-count v) #\•) v)))
  (define (node-selected? n) (option (node-el n) 'selected #f))
  (define (native-visible? tree n)
    (and (node-enabled? n) (not (node-inert? n)) (not (hidden-source? tree n))
         (not (modal-closing? tree))))
  (define (hidden-source? tree n)
    (and (node-inert? n)
         (let ([key (option (node-el n) 'shared #f)])
           (and key (exists (lambda (item)
                              (and (not (node-inert? item))
                                   (equal? key (option (node-el item) 'shared #f))))
                            (nodes tree))))))
  (define (node-painter n) (option (node-el n) 'paint #f))
  (define (control? n) (memq (node-role n) '(button checkbox field switch radio slider choice)))
  (define (available? n)
    (and n (node-enabled? n) (not (node-inert? n)) (positive? (l:width (node-bounds n)))
         (positive? (l:height (node-bounds n)))))
  (define-record-type (tree new-tree tree?)
    (fields (mutable root) (mutable flat) (mutable serial)
            (mutable focus) (mutable hover) (mutable capture)
            editor (mutable pointer)
            (mutable moving) (mutable reduced?) (mutable keyboard?)
            (mutable area) (mutable scrolls) (mutable revision) (mutable dragging)
            (mutable components) (mutable epoch) (mutable edge) (mutable thumb) (mutable mouse)
            (mutable contact) (mutable fingers)))
  (define (make-tree) (new-tree #f '() 0 #f #f #f (e:make-editor) #f '() #f #f #f '() 0 #f #f -1 #f #f #f #f '()))
  (define (forget-components! tree)
    (tree-components-set! tree #f)
    (tree-epoch-set! tree -1))
  (define (component-cells tree)
    (define cells '())
    (define (visit b)
      (when b
        (when (branch-cell b) (set! cells (cons (branch-cell b) cells)))
        (when (branch-children b) (vector-for-each visit (hashtable-values (branch-children b))))))
    (visit (tree-components tree))
    (for-each
      (lambda (n)
        (let ([row (option (node-el n) 'row-branch #f)])
          (when row (visit row))))
      (nodes tree))
    (reverse cells))
  (define (focus-visible? tree) (and (tree-focus tree) (tree-keyboard? tree)))
  (define (interaction tree n)
    (let ([id (node-id n)] [capture (tree-capture tree)])
      (cond [(not (node-enabled? n)) 'disabled]
            [(node-inert? n) 'idle]
            [(and capture (not (cadddr capture)) (eqv? id (car capture))) 'pressed]
            [(and (focus-visible? tree) (eqv? id (tree-focus tree))) 'focus]
            [(eqv? id (tree-hover tree)) 'hover]
            [else 'idle])))
  (define nodes tree-flat)
  (define (cursor tree) (e:cursor (tree-editor tree)))
  (define (composition tree)
    (let* ([ed (tree-editor tree)] [s (e:composition ed)])
      (if (e:secret? ed) (make-string (txt:grapheme-count s) #\•) s)))
  (define (selection tree) (e:selection (tree-editor tree)))
  (define (selected-text tree) (e:selected-text (tree-editor tree)))
  ;; A group or scroll viewport owns the exposed descendants, even through
  ;; layout-only wrappers. Never drop interactive children of a field.
  (define (semantic-items tree)
    (define out '())
    (define (visit n parent)
      (unless (node-inert? n)
        (let* ([container? (or (node-group n) (scrollable? n))]
               [expose? (and (or container? (control? n) (memq (node-role n) '(label progress)))
                             (not (option (node-el n) 'decorative #f)) (visible? n))])
          (when expose? (set! out (cons (cons n parent) out)))
          (let ([owner (if (and expose? container?) (node-id n) parent)])
            (for-each (lambda (child) (visit child owner)) (node-children n))))))
    (when (tree-root tree) (visit (tree-root tree) 0))
    (reverse out))
  (define (semantics tree) (map car (semantic-items tree)))
  (define (find-id tree id)
    (and id (find (lambda (n) (= (node-id n) id)) (nodes tree))))
  (define (focused tree) (find-id tree (tree-focus tree)))
  (define (focus-within? tree n)
    (let ([id (tree-focus tree)])
      (and id (let loop ([part n])
                (or (= id (node-id part)) (exists loop (node-children part)))))))
  (define (hovered tree) (find-id tree (tree-hover tree)))
  (define (point-in n x y)
    (let ([pt (unproject n x y)] [box (layout-box n)])
      (list (- (car pt) (l:x box)) (- (cdr pt) (l:y box)))))
  ;; A captured pointer may travel beyond the node. Hover never does.
  ;; Only opt-in targets add motion to the host's repaint comparison.
  (define (pointer-owner tree)
    (and (not (tree-dragging tree)) (not (tree-thumb tree))
         (let* ([p (tree-capture tree)] [n (if p (find-id tree (car p)) (hovered tree))])
           (and n (option (node-el n) 'track-pointer #f) (available? n)
                (not (departing? n)) n))))
  (define (tracked-pointer tree)
    (and (pointer-owner tree)
         (if (tree-capture tree) (tree-contact tree) (tree-pointer tree))))
  (define (local-pointer tree n)
    (and n (eq? n (pointer-owner tree))
         (let ([pt (if (tree-capture tree) (tree-contact tree) (tree-pointer tree))])
           (and pt (apply point-in n pt)))))
  (define (pressed tree)
    (let ([p (tree-capture tree)])
      (and p (not (cadddr p)) (find-id tree (car p)))))
  (define (pointer-shape tree)
    (define point (tree-mouse tree))
    (define p (tree-capture tree))
    (define (shape n)
      (and (not (node-inert? n)) (not (departing? n))
           (cond [(not (node-enabled? n)) 'unavailable]
                 [(option (node-el n) 'pointer-style #f)]
                 [(eq? (node-role n) 'field) 'text]
                 [(eq? (node-role n) 'slider) 'grab]
                 [(control? n) 'hand]
                 [else #f])))
    (and point (>= (car point) 0) (>= (cadr point) 0)
         (or (and (tree-thumb tree) 'grab)
             (and p (let ([n (find-id tree (car p))]) (and n (or (shape n) 'pointer))))
             (fold-left
               (lambda (hit n)
                 (if (and (or (control? n) (option (node-el n) 'pointer-style #f))
                          (apply inside-node? n point))
                     (or (shape n) hit) hit))
               'pointer (nodes tree)))))
  (define (raw-contacts? tree)
    (let ([active (tree-fingers tree)])
      (and (pair? active) (for-all (lambda (f) (eq? (finger-mode f) 'raw)) active))))
  (define (tracking-position? tree)
    (or (tree-dragging tree)
        (let ([p (tree-capture tree)])
          (and p (cadddr p)
               (let ([n (find-id tree (car p))])
                 (and n (not (option (node-el n) 'gestures #f))
                      (or (option (node-el n) 'preview #f) (eq? (node-role n) 'button))))))))
  (define (active-tooltip tree)
    (let ([n (or (pressed tree) (and (focus-visible? tree) (focused tree)) (hovered tree))])
      (and (available? n) (visible? n) (node-hint n) (cons n (node-hint n)))))
  (define (sync-editor! tree n new?)
    (let ([ed (tree-editor tree)])
      (if (and n (eq? (node-role n) 'field))
          (e:sync! ed (raw-value n) (eq? (node-input-mode n) 'password) (node-multiline? n) new?)
          (e:sync! ed "" #f #f #t))))
  (define (focus! tree n)
    (unless (eq? (focused tree) n)
      (tree-focus-set! tree (and n (node-id n)))
      (sync-editor! tree n #t)))

  (define (spacing theme n) (if (symbol? n) (t:space theme n) n))
  (define (avatar-size initials theme)
    (max 48 (min 96 (+ 12 (label-width initials theme (t:type-size theme 'control) 'bold)))))
  (define (preferred-width el theme)
    (cond
      [(assq 'width (element-options el)) => cdr]
      [(option el 'icon #f) (t:space theme 'control)]
      [(option el 'badge #f)
       => (lambda (text)
            (max 36 (min 240 (+ 20 (label-width text theme (t:type-size theme 'caption) 'semibold)))))]
      [(option el 'avatar #f) => (lambda (text) (avatar-size text theme))]
      [else #f]))
  (define (error-height el theme width)
    (let ([error (option el 'error #f)])
      (if error (* (validation-step theme) (length (validation-lines error theme width))) 0)))
  (define (default-height el theme width)
    (define (line-height) (ceiling (* 1.5 (element-font-size el theme))))
    (case (element-kind el)
      [(label)
       (let* ([w (option el 'width #f)]
              [layout (label-layout el theme (if (length-value? w) (min width w) width))])
         (if layout (p:layout-height layout) (max 32 (line-height))))]
      [(slider) (max 64 (+ 40 (t:type-size theme 'body)))]
      [(button checkbox field switch radio choice progress)
       (+ (max (t:space theme (if (eq? (element-kind el) 'field) 'field 'control))
               (+ (* (if (option el 'multiline #f) 5 1) (line-height)) (* 2 (t:space theme 'ring))
                  (if (and (option el 'tile #f) (option el 'value #f))
                      (+ 8 (ceiling (* 1.5 (t:type-size theme 'caption)))) 0)))
          (error-height el theme width))]
      [(surface) (and (option el 'avatar #f) (avatar-size (option el 'avatar #f) theme))]
      [else #f]))
  ;; Eager viewports measure along the scrolling axis only. Explicit sizes
  ;; win. Unconstrained spacers use the leftover part of the viewport.
  (define (wrap-items el theme width)
    (let ([default (cadr (option el 'args #f))] [auto? (option el 'fit-chips #f)])
      (map (lambda (child)
             (let* ([style (option child 'theme theme)]
                    [w (preferred-width child style)]
                    [w (min width
                         (cond [(length-value? w) w]
                               [(and auto? (option child 'chip #f))
                                (max default (+ 28 (control-text-width child style)))]
                               [else default]))]
                    [h (measure-content child theme #f w)])
               (l:item (element-key child) w (if (positive? h) h (t:space theme 'control)))))
           (element-children el))))
  (define (control-text-width el theme)
    (label-width (option el 'name "") theme (element-font-size el theme)
                 (option el 'font-weight 'normal)))
  ;; Retain one row while the labels fit. At narrow widths stack the
  ;; same keyed controls in reading order, preserving focus and input.
  (define (segment-widths el theme)
    (map (lambda (child) (max 44 (min 16384 (+ 24 (control-text-width child theme)))))
         (element-children el)))
  (define (stack-segments? widths gap width)
    (> (+ (apply + widths) (* gap (- (length widths) 1))) width))
  ;; A row distributes flexible widths before measuring paragraph heights.
  ;; Use the same allocation in scroll measurement and final placement.
  (define (wraps-text? el)
    (and (element-paragraph? el) (not (length-value? (option el 'height #f)))))
  (define (text-row el theme width)
    (and (eq? (element-kind el) 'row)
         (element-paragraph? el)
         (apply l:row (l:bounds 0 0 width 0) (spacing theme (car (option el 'args '()))) 'start
           (map (lambda (e)
                  (l:item (element-key e) (preferred-width e (option e 'theme theme)) #f))
                (element-children el)))))
  (define (measure-content el inherited horizontal? width)
    (let* ([theme (option el 'theme inherited)] [kind (element-kind el)]
           [explicit (if horizontal? (preferred-width el theme) (option el 'height #f))]
           [args (option el 'args '())]
           [w (option el 'width #f)]
           [width (if (length-value? w) (min width w) width)]
           [inner (if (memq kind '(inset surface)) (max 0 (- width (* 2 (spacing theme (car args))))) width)]
           [sizes (lambda () (map (lambda (e) (measure-content e theme horizontal? inner))
                                  (element-children el)))])
      (cond [(length-value? explicit) explicit]
            [(and (eq? kind 'wrap) (not horizontal?))
             (apply l:wrap-height width (spacing theme (car args)) (wrap-items el theme width))]
            [(and (not horizontal?) (default-height el theme width)) => values]
            [(and (not horizontal?) (text-row el theme width))
             => (lambda (row)
                  (apply max 0
                    (map (lambda (child)
                           (measure-content child theme #f
                             (l:width (l:bounds-of row (element-key child)))))
                         (element-children el))))]
            [(and (not horizontal?) (eq? kind 'row) (option el 'segments #f)
                  (stack-segments? (segment-widths el theme) (car args) width))
             (let ([xs (sizes)]) (+ (apply + xs) (* (- (length xs) 1) (car args))))]
            [(memq kind '(inset surface)) (+ (* 2 (spacing theme (car args))) (car (sizes)))]
            [(eq? kind (if horizontal? 'row 'column))
             (let ([xs (sizes)])
               (+ (apply + xs) (* (max 0 (- (length xs) 1)) (spacing theme (car args)))))]
            [(memq kind '(row column stack)) (apply max 0 (sizes))]
            [else 0])))
  ;; Resolve logical edges once for layout. Padding belongs to the scrolling
  ;; content, so it never shrinks the viewport or creates accessible rows.
  (define content-padding
    (case-lambda
      [(pad el) (content-padding pad pad pad pad el)]
      [(start top end bottom el)
       (unless (and (memq (element-kind el) '(scroll lazy-column lazy-row lazy-grid))
                    (for-all length-value? (list start top end bottom)))
         (error 'content-padding "expected nonnegative edges and a viewport"))
       (with el 'padding (list start top end bottom))]))
  (define (scroll-indicators mode el)
    (unless (and (memq mode '(auto always never))
                 (memq (element-kind el) '(scroll lazy-column lazy-row lazy-grid)))
      (error 'scroll-indicators "expected auto, always or never and a viewport"))
    (with el 'indicators mode))
  (define (padding el) (option el 'padding '(0 0 0 0)))
  (define (source-length src) (vector-length (source-items src)))
  (define (columns el box)
    (let ([minimum (option el 'minimum #f)])
      (if minimum (max 1 (exact (floor (/ (content-width el box) minimum)))) 1)))
  (define (source-window el lane box index)
    (let* ([src (option el 'source #f)] [h (source-extent src)] [cols (columns el box)]
           [x? (eq? 'horizontal (option el 'axis #f))] [height (span box x?)]
           [start (- (min (s:limit lane) (max 0 (s:position lane))) ((if x? car cadr) (padding el)))])
      (define (bound i) (max 0 (min (* cols i) (source-length src))))
      (if index
          (cons (bound (- (h:locate index start) 2))
                (bound (+ 3 (h:locate index (+ start height)))))
          (cons (bound (- (exact (floor (/ start h))) 2))
                (bound (+ 2 (exact (ceiling (/ (+ start height) h)))))))))
  (define (make-scroll-lane el old box theme interactive? reduced?)
    (and (memq (element-kind el) '(scroll lazy-column lazy-row lazy-grid))
      (let* ([src (option el 'source #f)] [x? (eq? 'horizontal (option el 'axis #f))]
             [cols (columns el box)]
             [length (if src (* (source-extent src) (ceiling (/ (source-length src) cols)))
                         (measure-content (car (element-children el)) theme x? (content-width el box)))]
             [pad (padding el)]
             [extra (if x? (+ (car pad) (caddr pad)) (+ (cadr pad) (cadddr pad)))]
             [end (max 0 (- (+ length extra) (span box x?)))]
             [lane (s:resize (and old (eq? (horizontal? old) x?) (node-lane old)) end)]
             [cmd (option el 'request #f)]
             [prev (and old (option (node-el old) 'request #f))])
        (cond
          [(and cmd (or (not prev) (not (equal? (caddr cmd) (caddr prev)))))
           (let ([next (s:make-lane end)])
             (if (eq? (car cmd) 'scroll-to-item)
                 (let ([goal (* (source-extent src) (quotient (cadr cmd) cols))])
                   (if (or reduced? (not interactive?)) (s:jump! next goal)
                       (begin (s:jump! next (s:position lane))
                              (s:wheel! next (- goal (s:position lane))))))
                 (s:jump! next (+ (cadr cmd) (if (eq? 'scroll-by (car cmd)) (s:position lane) 0))))
             next)]
          [(and old (option el 'minimum #f)
                (not (= cols (columns (node-el old) (node-destination old)))))
           (let* ([before (node-el old)] [prior (option before 'source #f)]
                  [stride (columns before (node-destination old))]
                  [offset (- (scroll-position old) (cadr (padding before)))]
                  [line (max 0 (exact (floor (/ offset (source-extent prior)))))]
                  [i (* line stride)]
                  [anchor (if (< i (source-length prior))
                              (matching-row src ((source-key prior) (vector-ref (source-items prior) i)) i) i)]
                  [next (s:make-lane end)])
             (s:jump! next (+ (cadr pad) (* (quotient anchor cols) (source-extent src))
                              (- offset (* line (source-extent prior)))))
             next)]
          [(not interactive?)
           (let ([next (s:make-lane end)]) (s:jump! next (s:position lane)) next)]
          [else lane]))))

  (define (content-box n)
    (let ([b (node-destination n)] [x? (horizontal? n)] [d (scroll-limit n)])
      (let ([p (padding (node-el n))] [rtl? (eq? 'rtl (node-direction n))])
        (l:inset (l:bounds (l:x b) (l:y b) (+ (l:width b) (if x? d 0)) (+ (l:height b) (if x? 0 d)))
                 (if rtl? (caddr p) (car p)) (cadr p) (if rtl? (car p) (caddr p)) (cadddr p)))))
  (define (row-builder old src width)
    (let* ([prior (and old (eq? src (option (node-el old) 'source #f)) (node-window old))]
           [existing (and prior (list->vector (node-children old)))]
           [seen (make-hashtable equal-hash equal?)])
      (lambda (i)
          (let* ([item (vector-ref (source-items src) i)]
                 [cached (and prior (<= (car prior) i) (< i (cdr prior))
                              (node-el (vector-ref existing (- i (car prior)))))]
                 [key (if cached (element-key cached) ((source-key src) item))])
            (l:item key #f #f)
            (when (hashtable-contains? seen key) (error 'lazy-column "duplicate row key" key))
            (hashtable-set! seen key #t)
            (let ([before (and cached (option cached 'row-branch #f))])
              (if (and before (not (element-dynamic? (branch-raw before)))
                       (eq? (branch-raw before) (r:peek (branch-cell before))))
                  cached
                  (let* ([b (resolve (memo key #f
                                       (lambda ()
                                         (if (source-wide? src) ((source-render src) item width)
                                             ((source-render src) item)))) before)]
                         [row (branch-result b)])
                    (if (and before (eq? row (branch-result before))) cached
                        (with row 'row-branch b)))))))))
  (define (rows-in range)
    (map (lambda (i) (+ (car range) i)) (iota (- (cdr range) (car range)))))

  (define (content-width el box)
    (let ([p (padding el)]) (max 0 (- (l:width box) (car p) (caddr p)))))
  (define (matching-row src key fallback)
    (define (match? i)
      (and (< i (source-length src))
           (equal? key ((source-key src) (vector-ref (source-items src) i)))))
    (if (match? fallback) fallback
        (let loop ([i 0])
          (cond [(= i (source-length src)) (min i fallback)]
                [(match? i) i]
                [else (loop (+ i 1))]))))
  (define (measured-window el src same box theme dir interactive?)
    (define width (content-width el box))
    (define height (l:height box))
    (define top (cadr (padding el)))
    (define extra (+ top (cadddr (padding el))))
    (define count (source-length src))
    (define old (and same (node-index same) same))
    (define prior (and old (option (node-el old) 'source #f)))
    (define reuse?
      (and old (eq? (source-items src) (source-items prior))
           (= width (content-width (node-el old) (node-destination old)))
           (= (source-extent src) (source-extent prior))
           (equal? (estimate-revision (source-measure src)) (estimate-revision (source-measure prior)))
           (eq? dir (node-direction old)) (equal? theme (node-theme old))))
    (define index (if reuse? (node-index old) (h:create count (source-extent src))))
    (define (limit) (max 0 (- (+ extra (h:offset index count)) height)))
    (define request (option el 'request #f))
    (define prev (and same (option (node-el same) 'request #f)))
    (define explicit? (and request (not (and prev (equal? (caddr request) (caddr prev))))))
    (define prior-lane (and same (node-lane same)))
    (define position (if prior-lane (s:position prior-lane) 0))
    (define target
      (if explicit?
          (+ (cadr request) (if (eq? 'scroll-by (car request)) position 0)) position))
    (define pinned?
      (if explicit? (and (> target 0) (>= target (limit)))
          (and prior-lane (positive? (s:limit prior-lane)) (>= position (s:limit prior-lane)))))
    ;; Preserve the first visible item's local offset. Only search for its
    ;; key when the data vector changed and the old index no longer matches.
    (define old-top (if old (cadr (padding (node-el old))) top))
    (define anchor?
      (and old (not explicit?) (not pinned?) (> target old-top) (positive? count)
           (positive? (source-length prior))))
    (define before (and anchor? (min (- (source-length prior) 1)
                                      (h:locate (node-index old) (- position old-top)))))
    (define anchor
      (cond [(not before) (min count (h:locate index (- target top)))]
            [(eq? (source-items src) (source-items prior)) before]
            [else (matching-row src ((source-key prior) (vector-ref (source-items prior) before)) before)]))
    (define local
      (if before (- position old-top (h:offset (node-index old) before))
          (- target top (h:offset index anchor))))
    (define build (row-builder (and reuse? old) src width))
    (define ready (make-eqv-hashtable))
    (define (position-lane)
      (let* ([end (limit)]
             [offset (if (< anchor count) (min local (max 0 (- (h:height index anchor) 1))) local)]
             [x (if pinned? end (+ top (h:offset index anchor) offset))])
        (if (and prior-lane interactive? (not explicit?))
            (s:reflow prior-lane end (- x position))
            (let ([a (s:make-lane end)]) (s:jump! a x) a))))
    ;; Small rows can reveal additional items. Each pass measures only
    ;; previously unseen rows, stopping when the visible range is covered.
    (let loop ()
      (let* ([a (position-lane)] [range (source-window el a box index)]
             [rows (rows-in range)] [changed? #f])
        (for-each
          (lambda (i)
            (unless (hashtable-contains? ready i)
              (let* ([row (build i)] [actual (measure-content row theme #f width)])
                (unless (and (length-value? actual) (>= actual 1))
                  (error 'lazy-column "measured row needs a positive intrinsic height or view/size" i))
                (hashtable-set! ready i row)
                (unless (= actual (h:height index i))
                  (set! changed? #t)
                  (h:record! index i actual))))) rows)
        (if changed? (loop)
            (vector a range index (map (lambda (i) (hashtable-ref ready i #f)) rows))))))

  (define (constraint el inherited width)
    (let ([theme (option el 'theme inherited)] [height (assq 'height (element-options el))])
      (l:item (element-key el) (preferred-width el theme)
              (if height (cdr height) (default-height el theme width)))))
  ;; Use the same inner rectangle for editing, IME placement and slot layout.
  ;; Shrink accessories together if necessary to leave room for the caret.
  (define (field-layout el box theme dir)
    (define edge (+ (t:space theme 'ring) 1))
    (define reserved (min (error-height el theme (l:width box))
                          (max 0 (- (l:height box) (* 2 edge) (element-font-size el theme)))))
    (define inner (l:inset box edge edge edge (+ edge reserved)))
    (define pad (max 0 (- (t:space theme 'md) edge)))
    (define (side key)
      (let ([slot (find (lambda (c) (eq? key (element-key c))) (element-children el))])
        (l:item key
          (if slot
              (let ([w (option (car (element-children slot)) 'width #f)])
                (if (length-value? w) w (t:space theme 'control)))
              pad) #f)))
    (define items (list (side 'leading) (l:item 'edit (l:flex 1 (min 16 (l:width inner)) #f) #f)
                        (side 'trailing)))
    (apply l:row inner 0 'center (if (eq? dir 'rtl) (reverse items) items)))
  (define (field-text-bounds n)
    (unless (eq? (node-role n) 'field) (error 'field-text-bounds "expected a field node"))
    (l:bounds-of (field-layout (node-el n) (node-bounds n) (node-theme n) (node-direction n)) 'edit))
  (define (arrange el bounds theme parents dir)
    (define (aligned value)
      (case value
        [(left) 'start] [(right) 'end]
        [else (if (eq? dir 'rtl) (case value [(start) 'end] [(end) 'start] [else value]) value)]))
    (define (compact? child) (option child 'compact #f))
    (define row (text-row el theme (l:width bounds)))
    (define (child-constraint child)
      (let* ([axis (and (pair? parents) (if (horizontal? (car parents)) 'row 'column))]
             [field (if (eq? axis 'row) 'width 'height)])
        (cond
          [(and row (wraps-text? child))
           (let ([width (l:width (l:bounds-of row (element-key child)))])
             (constraint (with child 'height (measure-content child theme #f width)) theme width))]
          [(and (memq (element-kind el) '(inset surface)) (wraps-text? child))
           (constraint child theme
             (max 0 (- (l:width bounds) (* 2 (spacing theme (car (option el 'args '())))))))]
          [(and (not (assq 'height (element-options child)))
                (or (compact? child)
                    (and (eq? (element-kind el) 'column) (wraps-text? child))
                    (and (eq? (element-kind child) 'row)
                         (exists compact? (element-children child)))))
           (constraint (with child 'height (measure-content child theme #f (l:width bounds))) theme (l:width bounds))]
          [(and (not (option child field #f))
                (or (and (eq? axis (element-kind el))
                         (memq (element-kind child) '(inset surface row column stack wrap)))
                    (and (eq? (element-kind el) 'column) (eq? (element-kind child) 'wrap))))
           (let ([n (measure-content child theme (eq? axis 'row) (l:width bounds))])
             (constraint (if (positive? n) (with child field n) child) theme (l:width bounds)))]
          [else (constraint child theme (l:width bounds))])))
    (let ([args (option el 'args '())]
          [items (if (eq? (element-kind el) 'wrap)
                       (wrap-items el theme (l:width bounds))
                       (map child-constraint (element-children el)))])
      (case (element-kind el)
        [(inset surface)
         (apply l:stack (l:inset bounds (spacing theme (car args))) 'center 'center items)]
        [(row column)
         (cond
           [(option el 'segments #f)
            (let* ([widths (segment-widths el theme)] [gap (car args)]
                   [h (default-height (car (element-children el)) theme (l:width bounds))]
                   [stack? (and (stack-segments? widths gap (l:width bounds))
                                (>= (l:height bounds) (* 44 (length items))))])
              (if stack?
                  (apply l:column bounds gap 'center items)
                  (let ([buttons (map (lambda (child w)
                                        (l:item (element-key child) (l:flex 1 w #f) h))
                                      (element-children el) widths)])
                    (apply l:row bounds gap 'center (if (eq? dir 'rtl) (reverse buttons) buttons)))))]
           [else
            (apply (if (eq? (element-kind el) 'row) l:row l:column)
                   bounds (spacing theme (car args))
                   (if (eq? 'column (element-kind el)) (aligned (cadr args)) (cadr args))
                   (if (and (eq? dir 'rtl) (eq? 'row (element-kind el))) (reverse items) items))])]
        [(field) (field-layout el bounds theme dir)]
        [(wrap) (apply l:wrap bounds (spacing theme (car args)) dir items)]
        [(matrix) (apply l:grid bounds (car args) (cadr args) dir items)]
        [(stack) (apply l:stack bounds (aligned (car args)) (cadr args) items)]
        [else #f])))

  ;; The layout pass always computes destinations. Only the presentation
  ;; bounds are sampled per frame, shared by painting, semantics and input.
  (define (shift box delta)
    (if delta (l:bounds (+ (l:x box) (car delta)) (+ (l:y box) (cdr delta))
                        (l:width box) (l:height box))
        box))
  (define (components b) (list (l:x b) (l:y b) (l:width b) (l:height b)))
  ;; A clock lives only while a painter requests it. Keep origins per mount
  ;; so a remount, a hidden node or a new key starts from zero.
  (define paint-time (make-thread-parameter #f))
  (define (animation-time key)
    (let ([sample (paint-time)])
      (unless sample (error 'animation-time "expected a UI paint callback"))
      (sample key)))
  (define marquee
    (case-lambda
      [(key overflow) (marquee key overflow 43 1.45)]
      [(key overflow speed hold)
       (unless (and (real? overflow) (finite? overflow))
         (error 'marquee "expected a finite overflow" overflow))
       (and (positive? overflow)
            (let ([time (animation-time (list 'marquee key overflow speed hold))])
              (and time (m:marquee-offset overflow time speed hold))))]))
  (define (make-frame-painter)
    (let ([previous '()])
      (lambda (now reduced? paint)
        (let ([active '()])
          (define (sample key)
            (and (not reduced?)
                 (let* ([seen (assoc key active)]
                        [origin (or seen (assoc key previous) (cons key (or (frame-origin) now)))])
                   (unless seen (set! active (cons origin active)))
                   (- now (cdr origin)))))
          (parameterize ([paint-time sample]) (paint))
          (set! previous active)
          (pair? active)))))

  (define (geometry same from box curve slide?)
    (and from curve
         (let* ([tracks (or (and same (node-geometry same)) (map m:at (components from)))]
                [next (if slide?
                          (list (m:retarget (car tracks) (l:x box) curve)
                                (m:retarget (cadr tracks) (l:y box) curve)
                                (m:at (l:width box)) (m:at (l:height box)))
                          (map (lambda (t goal) (m:retarget t goal curve)) tracks (components box)))])
           (and (exists m:moving? next) next))))
  (define (channels same el reduced? theme)
    (map (lambda (spec)
           (let* ([name (car spec)] [goal (cadr spec)]
                  [prior (cond [(and same (assq name (node-channels same))) => cdr]
                               [(eq? name panel-track) (m:at 0)]
                               [(and (eq? name 'dimming)
                                     (or (eq? 'backdrop (element-kind el))
                                         (eq? 'dialog (option el 'finish #f))))
                                (m:at 0)]
                               [else #f])])
             (cons name (if (and prior (not reduced?))
                            (m:retarget prior goal (resolve-curve theme (caddr spec)))
                            (m:at goal)))))
         (option el 'channels '())))
  (define (in-flight? n)
    (or (node-geometry n) (exists (lambda (entry) (m:moving? (cdr entry))) (node-channels n))))
  (define reduced-motion? tree-reduced?)
  (define (scrolling? tree)
    (exists (lambda (n) (s:moving? (node-lane n))) (tree-scrolls tree)))
  (define (animating? tree) (or (pair? (tree-moving tree)) (scrolling? tree) (lab:playing? tree)))
  (define (refresh-scroll! tree)
    (tree-revision-set! tree (+ 1 (tree-revision tree)))
    (if (exists (lambda (n)
                  (let ([range (node-window n)])
                    (and range
                      (not (equal? range
                        (source-window (node-el n) (node-lane n)
                                       (node-destination n) (node-index n)))))))
                (tree-scrolls tree))
        (arrange-tree! tree (node-el (tree-root tree)) (tree-area tree) #t)
        (refresh-hover! tree)))
  (define (scroll-to! tree n x)
    (unless (and (memq n (tree-scrolls tree)) (real? x) (finite? (inexact x)))
      (error 'scroll-to! "expected a mounted viewport and a finite offset" x))
    (s:jump! (node-lane n) x)
    (refresh-scroll! tree))
  (define (scroll-by! tree n dx) (scroll-to! tree n (+ (scroll-position n) dx)))
  (define (step-scroll! tree step)
    (when (scrolling? tree)
      (for-each (lambda (n) (let ([a (node-lane n)]) (when (s:moving? a) (step a))))
                (tree-scrolls tree))
      (refresh-scroll! tree)))
  (define (sample! tree step)
    (define moved? #f)
    (define retired? #f)
    ;; Approaching a half-pixel from below can flip rounding on the final
    ;; frame. Settle the shared origin at spring precision without rounding
    ;; individual children or discarding track velocity during reversal.
    (define (origin-value track)
      (let ([x (m:value track)] [end (m:target track)])
        (if (< (abs (- x end)) .0001) end x)))
    (define (sample-node! n)
      (when (node-geometry n)
        (set! moved? #t)
        (let* ([next (map step (node-geometry n))]
               [moving (and (exists m:moving? next) next)])
          (node-geometry-set! n moving)
          (when (and (not moving) (option (node-el n) 'departing #f))
            (set! retired? #t))
          (node-raw-set! n
            (if moving
                (l:bounds (origin-value (car next)) (origin-value (cadr next))
                          (max 0 (m:value (caddr next))) (max 0 (m:value (cadddr next))))
                (node-destination n)))))
      (when (node-effect n) (set! moved? #t))
      (node-channels-set! n
        (map (lambda (entry) (cons (car entry) (step (cdr entry)))) (node-channels n)))
      (when (and (option (node-el n) 'modal-exit #f) (not (in-flight? n)))
        (set! retired? #t)))
    (for-each sample-node! (tree-moving tree))
    ;; Include the last, settled sample. Painter-only channels do not
    ;; change bounds and can reuse the last accessibility snapshot.
    (when moved? (tree-revision-set! tree (+ 1 (tree-revision tree))))
    (if retired?
        (arrange-tree! tree (node-el (tree-root tree)) (tree-area tree) #t)
        (begin (tree-moving-set! tree (filter in-flight? (tree-moving tree)))
               (refresh-hover! tree)))
    (animating? tree))
  (define (advance! tree dt)
    (unless (and (real? dt) (finite? dt) (>= dt 0))
      (error 'advance! "expected a nonnegative finite interval" dt))
    (when (lab:tick! tree dt)
      (tree-revision-set! tree (+ 1 (tree-revision tree)))
      (refresh-hover! tree))
    (if (and (animating? tree) (> dt 0))
        (begin (step-scroll! tree (lambda (a) (s:advance! a dt)))
               (sample! tree (lambda (t) (m:advance t dt))))
        (animating? tree)))
  (define (set-reduced-motion! tree flag)
    (unless (boolean? flag) (error 'set-reduced-motion! "expected a boolean" flag))
    (when (and flag (not (tree-reduced? tree))) (lab:clear! tree))
    (tree-reduced?-set! tree flag)
    (when (and flag (animating? tree)) (step-scroll! tree s:settle!) (sample! tree m:finish)))

  ;; Match only children under the same surviving parent. Every incarnation
  ;; has a unique ID, including a key removed and later reinserted.
  (define (same-box? a b)
    (and (= (l:x a) (l:x b)) (= (l:y a) (l:y b))
         (= (l:width a) (l:width b)) (= (l:height a) (l:height b))))
  (define (reconcile! tree el area)
    (let* ([old (tree-area tree)]
           [rev (r:epoch)]
           [branch (and (element-dynamic? el) (resolve el (tree-components tree)))]
           [rows? (and (not (= rev (tree-epoch tree))) (exists node-window (tree-scrolls tree)))])
      (arrange-tree! tree (if branch (branch-result branch) el) area rows?)
      (tree-components-set! tree branch)
      (tree-epoch-set! tree rev)
      ;; A soft keyboard can cover the focused field in a scroll view.
      ;; Do this on shrink only, so subsequent drags can scroll away.
      (let ([n (focused tree)])
        (when (and old (< (l:height area) (l:height old)) n (eq? (node-role n) 'field))
          (reveal! tree n)))
      tree))
  ;; The slot stores only the requested child. Its outgoing description
  ;; lives on the mounted node, never in the next model or a global cache.
  (define (presence-layout slot spec same box reduced?)
    (let* ([open? (pair? (element-children slot))]
           [old (and same (pair? (node-children same)) (car (node-children same)))]
           [motion (if open? (car spec) (cdr spec))]
           [curve (edge-motion-curve motion)]
           [source (if open? (car (element-children slot))
                       (and old curve (not reduced?)
                            (or (node-geometry old) (not (option (node-el old) 'departing #f)))
                            (option (node-el old) 'presence-source #f)))])
      (if (not source) slot
          (let* ([offset (option source 'offset '(0 . 0))]
                 [x (car offset)] [y (cdr offset)]
                 [w (l:width box)] [h (l:height box)]
                 [edge (edge-motion-edge motion)]
                 [dx (case edge [(left) (- (or (option source 'width #f) w))]
                                  [(right) w] [else x])]
                 [dy (case edge [(top) (- (or (option source 'height #f) h))]
                                  [(bottom) h] [else y])]
                 [child (slide open? [x y curve] [dx dy curve]
                          (with source 'presence-source source))])
            (make-element (element-key slot) 'stack (element-options slot)
              (list (if open? child (with child 'departing #t))))))))
  (define (departing? n)
    (and (node-inert? n)
         (or (option (node-el n) 'departing #f)
             (and (node-frame n) (departing? (node-frame n))))))
  ;; Keep focus identity and an outgoing panel on this mount, never on a
  ;; shared description. The backdrop has its own channel and no movement.
  ;; The host retains only paintable outgoing children. The model can drop
  ;; the content as soon as the user requests dismissal.
  (define (modal-layer key base content dismiss style dismiss-on-outside?)
    (define page (stack 'page 'start 'start base))
    (define (outside event)
      (and dismiss-on-outside? (eq? 'tap (car event)) dismiss))
    (unless (and (memq style '(dialog sheet left right)) (boolean? dismiss-on-outside?))
      (error 'modal-layer "expected a modal style and boolean outside policy"))
    (with
      (clip-children
        (if content
            (on-back dismiss
              (stack key (if (memq style '(left right)) style 'center)
                (if (eq? style 'sheet) 'end 'center)
                page (gestures outside (backdrop 'scrim #t))
                (gestures (lambda (event) #f)
                  (constrain-like content (stack 'panel 'center 'center content)))))
            (inherit-actions base
              (stack key (if (memq style '(left right)) style 'center)
                (if (eq? style 'sheet) 'end 'center) page))))
      'modal style))
  (define (popover key base anchor content dismiss outside?)
    (unless (or (string? anchor) (symbol? anchor) (and (integer? anchor) (exact? anchor)))
      (error 'popover "expected an anchor key" anchor))
    (with (modal-layer key base content dismiss 'dialog outside?) 'anchor anchor))

  ;; Measure against the freshly arranged base, including any scroll offset.
  ;; Align the logical leading edge and flip above the anchor when necessary.
  (define (anchored-box host page key box panel)
    (define match #f)
    (define (visit n)
      (when (and (equal? key (node-key n)) (visible? n))
        (when match (error 'popover "ambiguous visible anchor" key))
        (set! match n))
      (for-each visit (node-children n)))
    (for-each visit (node-children page))
    (if (not match) panel
        (let* ([outer (node-bounds host)] [anchor (node-visible-bounds match)]
               [x (- (l:x anchor) (l:x outer))] [y (- (l:y anchor) (l:y outer))]
               [w (l:width panel)] [h (l:height panel)]
               [left (if (eq? (node-direction match) 'rtl) (+ x (- (l:width anchor) w)) x)]
               [below (+ y (l:height anchor) 4)] [above (- y 4)]
               [under (max 0 (- (l:height box) below))]
               [down? (or (>= under h) (>= under above))]
               [height (min h (max 0 (if down? under above)))])
          (if (zero? height) panel
              (l:bounds (+ (l:x box) (l:clamp left 0 (max 0 (- (l:width box) w))))
                        (+ (l:y box) (if down? below (- above height))) w height)))))
  (define (modal-closing? tree)
    (exists (lambda (n) (option (node-el n) 'modal-exit #f)) (tree-moving tree)))
  (define (modal-layout el same style box theme reduced? focus restore!)
    (define children (element-children el))
    (define open? (pair? (cdr children)))
    (define old (and same (option (node-el same) 'modal #f)
                     (pair? (cdr (node-children same))) (node-children same)))
    (define origin (if old (option (node-el (car old)) 'focus-origin #f) focus))
    (define dialog? (eq? style 'dialog))
    (define timing (if dialog? 'quick 'move))
    (define leaving?
      (and (not open?) old (not reduced?)
           ;; A disabled or zero-duration theme has no final frame to
           ;; retire an inert layer. Restore the page immediately.
           (let ([fade (cdr (assq 'dimming (node-channels (cadr old))))])
             (or (m:moving? (m:retarget fade 0 (t:motion theme timing)))
                 (and (not dialog?) (option (node-el (caddr old)) 'modal-exit #f)
                      (in-flight? (caddr old)))))))
    (if (not (or open? leaving?))
        (begin (when (and old origin) (restore! origin)) el)
        (let* ([source (if open? (caddr children) (option (node-el (caddr old)) 'modal-source #f))]
               [source (if (option el 'anchor #f)
                           (let* ([w (or (option source 'width #f) (min 280 (l:width box)))]
                                  [h (or (option source 'height #f)
                                         (measure-content source theme #f
                                           (if (length-value? w) (min w (l:width box)) (l:width box))))])
                             (size w (if (and (length-value? h) (zero? h)) #f h) source))
                           source)]
               [layout (l:stack box 'center 'center (constraint source theme (l:width box)))]
               [size (l:bounds-of layout 'panel)]
               [dx (case style [(left) (- (l:width size))] [(right) (l:width size)] [else 0])]
               [dy (if (eq? style 'sheet) (l:height size) 0)]
               [level (if open? 1 0)]
               [page (inert #t (with (car children) 'focus-origin origin))]
               [scrim (animate 'dimming level timing
                        (if open? (cadr children) (inert #t (backdrop 'scrim #t))))]
               [frame (with source 'modal-source source)]
               ;; Keep local coordinates, but never tween the placement of a
               ;; centered or anchored popup. Its entire subtree fades in place.
               [panel (if dialog?
                          (animate 'dimming level timing
                            (with (with (transition #f (inert (not open?) frame))
                                        'slide (if open? 'open 'closed))
                                  'finish 'dialog))
                          (slide open? [0 0 'move] [dx dy 'move] frame))])
          (define (layer part)
            (if open? part (with (with part 'departing #t) 'modal-exit #t)))
          (make-element (element-key el) 'stack (element-options el)
            (list page (layer scrim) (layer panel))))))
  (define (arrange-tree! tree el area scrolling?)
    (define restore #f)
    (define failed #f)
    (define (restore! id) (set! restore id))
    (define last-id (tree-serial tree))
    (define prior-field
      (and (tree-focus tree)
           (find (lambda (n) (and (eq? 'field (node-role n)) (pair? (node-children n))
                                  (focus-within? tree n))) (nodes tree))))
    (define serial last-id)
    ;; A shared element borrows geometry only. It never inherits focus,
    ;; node identity or a captured pointer from a different screen.
    (define donors #f)
    (define (donor-box key parents)
      (unless donors
        (set! donors (make-hashtable equal-hash equal?))
        (for-each
          (lambda (n)
            (let ([tag (option (node-el n) 'shared #f)])
              (when (and tag (not (node-inert? n)) (visible? n))
                (hashtable-set! donors tag (and (not (hashtable-contains? donors tag)) (node-bounds n))))))
          (nodes tree)))
      (let ([world (hashtable-ref donors key #f)])
        (and world
          (fold-left
            (lambda (box parent)
              (let ([p (scroll-position parent)])
                (shift box (if (horizontal? parent) (cons p 0) (cons 0 p)))))
            world parents))))
    (define (build el box old enabled? inert? inherited parent-theme parents inherited-dir entry frame clip panel)
      (let* ([same (and old (equal? (node-key old) (element-key el))
                         (eq? (node-role old) (element-kind el)) old)]
             [theme (option el 'theme parent-theme)]
             [dir (option el 'direction inherited-dir)]
             [tag (option el 'shared #f)]
             [slide (option el 'slide #f)]
             [curve (option el 'transition (or inherited (and tag 'move)))]
             [entry (and (not same) (option el 'entry entry))]
             [box (shift box (option el 'offset #f))]
             [form-spec (and (eq? (element-kind el) 'scroll) (option el 'form #f))]
             [enabled? (and enabled? (not (and form-spec (vector-ref form-spec 1)))
                            (not (option el 'disabled #f)))]
             [inert? (or inert? (option el 'inert #f))])
        (if (and same (not scrolling?) (eq? el (node-el same)) (eq? enabled? (node-enabled? same))
                 (eq? frame (node-frame same))
                 (eq? clip (node-clip same))
                 (eq? panel (node-panel-parent same))
                 (eq? parents (node-parents same)) (eq? dir (node-direction same)) (eq? inert? (node-inert? same))
                 (eq? theme (node-theme same)) (eq? curve (node-curve same))
                 (same-box? (node-destination same) box))
            same
            (let* ([id (if same (node-id same) (begin (set! serial (+ 1 serial)) serial))]
                   [animate? (and curve (not (reduced-motion? tree))
                                  ;; A settled, hidden panel stays offscreen on resize.
                                  (not (and (eq? slide 'closed) same (not (node-geometry same))
                                            (eq? (option (node-el same) 'slide #f) 'closed))))]
                   [donor (and animate? tag (not inert?) (or (not same) (node-inert? same))
                               (donor-box tag parents))]
                   [from (and animate?
                              (cond [donor (frame-shift donor frame -1)]
                                    [same (node-raw same)]
                                    [entry (shift box entry)]
                                    [else #f]))]
                   [tracks (geometry (and (not donor) same) from box (resolve-curve theme curve) slide)]
                   [src (option el 'source #f)]
                   [interactive? (and enabled? (not inert?))]
                   [measured (and src (source-measure src)
                                  (measured-window el src same box theme dir interactive?))]
                   [index (and measured (vector-ref measured 2))]
                   [viewport (if form-spec (form-content el form-spec) el)]
                   [lane (if measured (vector-ref measured 0)
                             (make-scroll-lane viewport same box theme interactive? (reduced-motion? tree)))]
                   [window (and src (if measured (vector-ref measured 1)
                                        (source-window el lane box #f)))]
                   [n (make-node id el box enabled? inert? '() curve theme
                        (cond [(not tracks) box]
                              [slide (l:bounds (l:x from) (l:y from) (l:width box) (l:height box))]
                              [else from]) tracks
                        (channels same el (reduced-motion? tree) theme) parents lane window dir frame clip
                        (and lane (not (eq? (option el 'indicators 'auto) 'never))
                             (or (and same (node-indicator same)) (make-indicator (s:position lane) #f #f)))
                        index panel (option el 'panel-effect #f))]
                   [child-clip (if (option el 'clip-children #f) n clip)]
                   [chain (if lane (cons n parents) parents)]
                   [previous (make-hashtable equal-hash equal?)])
              (define (place child area)
                ;; A slide moves as one surface. Explicit child transitions
                ;; can still animate within it, independent of its position.
                ;; A top-level modal owns the whole window for dimming and
                ;; dismissal. Its page and panel still respect the safe area.
                (let ([screen (and (eq? (element-key child) 'scrim)
                                   (option el 'modal #f) (option el 'root-viewport #f))])
                  (build child (cond [screen screen]
                                     [slide (l:bounds (- (l:x area) (l:x box)) (- (l:y area) (l:y box))
                                                      (l:width area) (l:height area))]
                                     [else area])
                         (hashtable-ref previous (element-key child) #f)
                         enabled? inert? (and (not slide) curve) theme chain dir
                         (and (not slide) entry) (if slide n frame) (if screen clip child-clip) (owner-panel n))))
              (when same
                (for-each (lambda (n) (hashtable-set! previous (node-key n) n))
                          (node-children same)))
              (node-children-set! n
                (cond
                  [src
                   (let* ([h (source-extent src)] [inner (content-box n)] [rows (rows-in window)]
                          [cols (columns el box)] [w (/ (l:width inner) cols)]
                          [elements (if measured (vector-ref measured 3)
                                        (map (row-builder same src #f) rows))])
                     (map (lambda (child i)
                            (if (horizontal? n)
                                (place child (l:bounds
                                  (if (reverse-row? n)
                                      (- (+ (l:x box) (l:width box)) (car (padding el)) (* (+ i 1) h))
                                      (+ (l:x inner) (* i h))) (l:y inner) h (l:height inner)))
                                (let* ([y (if index (h:offset index i) (* (quotient i cols) h))]
                                       [col (modulo i cols)] [size (if index (h:height index i) h)])
                                  (place child (l:bounds
                                    (+ (l:x inner) (* w (if (eq? dir 'rtl) (- cols col 1) col)))
                                    (+ (l:y inner) y) w size)))))
                          elements rows))]
                  [lane (list (place (car (element-children viewport)) (content-box n)))]
                  [else
                   (let* ([spec (option el 'presence #f)]
                          [style (option el 'modal #f)]
                          [container
                           (cond [spec (presence-layout el spec same box (reduced-motion? tree))]
                                 [style (modal-layout el same style box theme (reduced-motion? tree)
                                                      (tree-focus tree) restore!)]
                                 [else el])]
                          [layout (arrange container box theme parents dir)]
                          [parts (element-children container)]
                          [anchor (and style (option el 'anchor #f))]
                          [children
                           (if (and anchor (pair? (cdr parts)))
                               (let* ([page (place (car parts) (l:bounds-of layout 'page))]
                                      [panel (anchored-box n page anchor box (l:bounds-of layout 'panel))])
                                 (list page (place (cadr parts) (l:bounds-of layout 'scrim))
                                       (place (caddr parts) panel)))
                               (map (lambda (child) (place child (l:bounds-of layout (element-key child))))
                                    parts))])
                     (if (and spec (pair? children) (option (node-el (car children)) 'departing #f)
                              (not (node-geometry (car children))))
                         '() children))]))
              (when (and form-spec interactive? (vector-ref form-spec 0) (not failed))
                (let ([prior (and same (option (node-el same) 'form #f))])
                  (when (or (not prior) (vector-ref prior 1)
                            (not (equal? (vector-ref form-spec 0) (vector-ref prior 0))))
                    (set! failed
                      (let first ([item n])
                        (cond [(and (eq? 'field (node-role item)) (available? item) (node-error item)) item]
                              [(and (not (eq? item n)) (option (node-el item) 'form #f)) #f]
                              [else (exists first (node-children item))]))))))
              ;; Closing a suggestion list should return the caret to its input.
              (when (and same (tree-focus tree)
                         (let ([group (option (node-el same) 'navigation #f)])
                           (and group (eq? 'suggest (car group)) (cdr group)))
                         (not (option el 'navigation #f))
                         (focus-within? tree same) (pair? (node-children n)))
                (restore! (node-id (car (node-children n)))))
              n))))
    (define (flatten n rest) (cons n (fold-right flatten rest (node-children n))))
    (constraint el t:night (l:width area))
    (let ([root (build el area (tree-root tree) #t #f #f t:night '() 'auto #f #f #f #f)])
      (tree-root-set! tree root)
      (tree-flat-set! tree (flatten root '()))
      (tree-area-set! tree area)
      (tree-scrolls-set! tree (filter node-lane (nodes tree)))
      (tree-moving-set! tree (filter in-flight? (nodes tree)))
      (lab:mount! tree (tree-reduced? tree) (nodes tree) node-id node-key node-geometry node-channels
                  (lambda (n) (components (node-destination n))))
      (tree-serial-set! tree serial)
      (when (> serial last-id)
        (let ([first (find (lambda (n)
                             (and (> (node-id n) last-id) (control? n)
                                  (option (node-el n) 'autofocus #f)
                                  (available? n) (autofocus-visible? n)))
                           (nodes tree))])
          (when first (focus! tree first)))))
    ;; A new handler on a re-enabled or replacement view never inherits an
    ;; old stroke. Keep the suppressed ids until their physical releases.
    (for-each
      (lambda (f)
        (let ([n (owner tree f)])
          (when (case (finger-mode f)
                  [(raw) (not (touch-handler n 'on-touch))]
                  [(pair waiting) (not (touch-handler n 'on-pinch))]
                  [else #f])
            (finger-mode-set! f 'ignore))))
      (tree-fingers tree))
    (when restore
      (let ([target (find-id tree restore)])
        (when (and (available? target) (visible? target)) (focus! tree target))))
    ;; Keyboard activation of an accessory can remove it (for example Clear).
    (when (and prior-field (not (focused tree)))
      (let ([owner (find-id tree (node-id prior-field))])
        (when (available? owner) (focus! tree owner))))
    (let ([n (focused tree)] [p (tree-capture tree)])
      (unless (available? n)
        (tree-focus-set! tree #f)
        (sync-editor! tree #f #t))
      (when (and (available? n) (eq? (node-role n) 'field))
        (sync-editor! tree n #f))
      (when (and p (not (available? (find-id tree (car p)))))
        (tree-capture-set! tree #f)
        (tree-dragging-set! tree #f))
      (when (tree-thumb tree)
        (let ([owner (find-id tree (car (tree-thumb tree)))])
          (unless (and owner (rail owner)) (tree-thumb-set! tree #f))))
      (refresh-hover! tree))
    ;; Keyboard-opened overlays take focus even when no child requested
    ;; autofocus. Pointer-opened forms must not summon the soft keyboard.
    (when (and (tree-keyboard? tree) (not (focused tree)) (not (modal-closing? tree)))
      (let ([panel (find (lambda (n) (and (not (node-inert? n))
                                          (option (node-el n) 'modal-source #f)))
                         (reverse (nodes tree)))])
        (when panel
          (let first ([item panel])
            (if (and (control? item) (available? item))
                (begin (focus! tree item) (reveal! tree item) #t)
                (exists first (node-children item)))))))
    (when failed
      (focus! tree failed)
      (reveal! tree failed))
    tree)

  (define (target tree x y)
    ;; A disabled control still blocks hits on controls underneath it.
    (fold-left
      (lambda (hit n)
        (if (and (or (control? n) (scrollable? n) (option (node-el n) 'gestures #f)
                     (option (node-el n) 'on-touch #f) (option (node-el n) 'on-pinch #f)
                     (option (node-el n) 'track-pointer #f) (option (node-el n) 'on-point #f))
                 (inside-node? n x y))
            (cond [(departing? n) hit]
                  [(available? n) n]
                  [(not (node-inert? n))
                   (find (lambda (p) (and (available? p) (scrollable? p))) (node-parents n))]
                  [else #f])
            hit))
      #f (nodes tree)))

  ;; Resolve indicators through the hit's ancestors. An overlaid panel
  ;; therefore wins over a rail behind it, including in a nested pane.
  (define-record-type indicator (fields (mutable position) (mutable hot?) (mutable fade)))
  (define (rail n)
    (and (node-indicator n) (available? n) (scrollable? n)
      (let* ([b (node-visible-bounds n)] [x? (horizontal? n)]
             [size (span b x?)] [cross (span b (not x?))]
             [length (- size 8)] [limit (scroll-limit n)]
             [thumb (max (min 32 (/ length 2)) (* length (/ size (+ size limit))))]
             [travel (- length thumb)] [start (+ 4 (origin b x?))]
             [fraction (max 0 (min 1 (/ (scroll-position n) limit)))]
             [offset (* travel (if (reverse-row? n) (- 1 fraction) fraction))]
             [width (min (t:space (node-theme n) 'indicator) (/ cross 3))]
             [edge (+ (origin b (not x?))
                      (if (and (not x?) (eq? (node-direction n) 'rtl)) 3 (- cross width 3)))])
        (and (> length 8) (> cross 12) (> width 0)
             (list (if x? (l:bounds (+ start offset) edge thumb width)
                          (l:bounds edge (+ start offset) width thumb))
                   start travel)))))
  (define (edge-at hit x y)
    (find (lambda (n)
            (let ([r (rail n)])
              (and r
                   (let* ([x? (horizontal? n)] [b (car r)]
                          [d (- (if x? y x) (origin b (not x?)))])
                     (<= -4 d (+ 4 (span b (not x?))))))))
          (chain hit)))
  (define (refresh-hover! tree)
    (let* ([point (tree-pointer tree)] [hit (and point (apply target tree point))]
           [edge (and hit (apply edge-at hit point))]
           [id (and edge (node-id edge))])
      (unless (eqv? id (tree-edge tree))
        (tree-edge-set! tree id)
        (tree-revision-set! tree (+ 1 (tree-revision tree))))
      (tree-hover-set! tree (and hit (node-id (or edge hit))))))
  (define (move-thumb! tree n x y)
    (let ([r (rail n)] [grab (tree-thumb tree)])
      (when r
        (let ([offset (- (if (horizontal? n) x y) (cadr r) (cdr grab))])
          (scroll-to! tree n (* (scroll-limit n)
                              (/ (if (reverse-row? n) (- (caddr r) offset) offset) (caddr r))))))))
  (define (grab-thumb! tree n x y)
    (let* ([b (car (rail n))] [x? (horizontal? n)] [len (span b x?)]
           [d (- (if x? x y) (origin b x?))])
      (tree-thumb-set! tree (cons (node-id n) (if (<= 0 d len) d (/ len 2))))
      (move-thumb! tree n x y)))
  (define (indicator-opacity tree n)
    (let* ([s (node-indicator n)] [pos (scroll-position n)] [id (node-id n)]
           [hot? (or (eq? 'always (option (node-el n) 'indicators #f))
                     (eqv? id (tree-edge tree))
                     (and (tree-thumb tree) (eqv? id (car (tree-thumb tree)))))]
           [moved? (not (= pos (indicator-position s)))])
      (when (or moved? (and (not hot?) (indicator-hot? s)))
        (indicator-fade-set! s (list 'indicator id pos (indicator-hot? s))))
      (indicator-hot?-set! s hot?)
      (indicator-position-set! s pos)
      (cond [hot? 1]
            [(reduced-motion? tree) (indicator-fade-set! s #f) (if (eqv? id (tree-dragging tree)) 1 0)]
            [(indicator-fade s)
             (let ([dt (animation-time (indicator-fade s))])
               (cond [(or (not dt) (>= dt .85)) (indicator-fade-set! s #f) 0]
                     [else (min 1 (/ (- .85 dt) .2))]))]
            [else 0])))
  ;; Flush immediately after the viewport's descendants, before the next
  ;; sibling. Indicators add neither layout children nor accessibility nodes.
  (define (make-indicator-painter tree draw)
    (let ([pending '()])
      (define (visit next queue?)
        (let loop ()
          (when (and (pair? pending) (not (and next (memq (car pending) (node-parents next)))))
            (let* ([n (car pending)] [r (rail n)])
              (when r
                (let ([alpha (indicator-opacity tree n)])
                  (when (positive? alpha) (draw n (car r) alpha)))))
            (set! pending (cdr pending))
            (loop)))
        (when (and queue? next (node-indicator next))
          (set! pending (cons next pending))))
      (case-lambda
        [(next) (visit next #t)]
        [(next queue?) (visit next queue?)])))

  (define (chain n)
    (cond [(not n) '()]
          [(node-lane n) (cons n (node-parents n))]
          [else (node-parents n)]))
  (define (can-scroll? n amount)
    (if (positive? amount) (< (scroll-position n) (scroll-limit n)) (> (scroll-position n) 0)))
  (define (pick-axis candidates x? amount)
    (let ([matching (filter (lambda (p)
                              (and (available? p) (scrollable? p) (eq? x? (horizontal? p))))
                            candidates)])
      (or (find (lambda (p) (can-scroll? p (logical-delta p amount))) matching)
          (and (pair? matching) (car matching)))))
  (define (wheel! tree dy dx point)
    (define candidates
      (if point (chain (apply target tree point))
          (if (focused tree) (chain (focused tree)) (tree-scrolls tree))))
    (let* ([x? (> (abs dx) (abs dy))]
           [v (if x? dx dy)]
           [n (or (pick-axis candidates x? (- v))
                  (and (not x?) (pick-axis candidates #t (- v))))])
      (if (and n (not (zero? v)))
          (let* ([src (option (node-el n) 'source #f)]
                 [step (if src (min 144 (* 2 (source-extent src))
                                    (* .875 (span (node-bounds n) (horizontal? n)))) 44)]
                 [delta (* (if x? (logical-delta n (- v)) (- v)) step)])
            ;; Precision devices already stream fractional movement.
            (if (and src (integer? v) (not (reduced-motion? tree)))
                (begin (s:wheel! (node-lane n) delta) (refresh-scroll! tree))
                (scroll-by! tree n delta))
            #f)
          (let ([handler (and (not (modal-closing? tree)) (root-option tree 'wheel))])
            (and handler
                 (if (and point (logbit? 3 (procedure-arity-mask handler))
                          (not (logbit? 1 (procedure-arity-mask handler))))
                     (handler dy (car point) (cadr point))
                     (and (logbit? 1 (procedure-arity-mask handler)) (handler dy))))))))
  (define (page! tree n direction)
    (scroll-by! tree n (* direction .875 (span (node-bounds n) (horizontal? n)))))
  (define (key-scroll! tree n key)
    (let* ([choices (if (and n (pair? (chain n))) (chain n) (tree-scrolls tree))]
           [viewport (find (lambda (p)
                             (and (available? p) (scrollable? p)
                               (case key
                                 [(left right) (horizontal? p)]
                                 [(up down) (not (horizontal? p))]
                                 [else #t]))) choices)])
      (when viewport
        (case key
          [(home) (scroll-to! tree viewport 0)]
          [(end) (scroll-to! tree viewport (scroll-limit viewport))]
          [(page-up page-down) (page! tree viewport (if (eq? key 'page-up) -1 1))]
          [(left up) (scroll-by! tree viewport (logical-delta viewport -44))]
          [(right down) (scroll-by! tree viewport (logical-delta viewport 44))])
        ;; A jump can retire the focused row before the next key arrives.
        ;; Keep keyboard navigation in this viewport, away from page actions.
        (when (and n (control? n) (memq viewport (node-parents n))
                   (or (memq key '(home end)) (not (focused tree))
                       (not (visible? (focused tree)))))
          (let* ([owner (node-id viewport)]
                 [back? (memq key '(end page-down down right))]
                 [target (find (lambda (item)
                                 (and (control? item) (available? item) (visible? item)
                                      (exists (lambda (p) (= owner (node-id p))) (node-parents item))))
                               (if back? (reverse (nodes tree)) (nodes tree)))])
            (when target (focus! tree target)))))
      #f))
  ;; Follow item order through the overscan buffer. Revealing the chosen
  ;; control mounts the next buffer before the following key arrives.
  (define (move-item! tree n key)
    (define (inside? root)
      (or (eq? n root) (exists inside? (node-children root))))
    (define (first-control root)
      (or (and (control? root) (available? root) root)
          (exists first-control (node-children root))))
    (and (pair? (node-parents n))
         (let* ([p (car (node-parents n))] [role (node-role p)]
                [dx (if (eq? 'rtl (node-direction p)) -1 1)]
                [cols (columns (node-el p) (node-destination p))]
                [step (case key [(left) (- dx)] [(right) dx]
                              [(up) (and (eq? role 'lazy-grid) (- cols))]
                              [(down) (and (eq? role 'lazy-grid) cols)] [else #f])])
           (and step (memq role '(lazy-row lazy-grid))
                (let loop ([xs (node-children p)] [i 0])
                  (cond [(null? xs) #f]
                        [(inside? (car xs))
                         (let* ([j (+ i step)] [all (node-children p)]
                                [to (and (<= 0 j) (< j (length all)) (first-control (list-ref all j)))])
                           (when to (focus! tree to) (reveal! tree to))
                           #t)]
                        [else (loop (cdr xs) (+ i 1))]))))))
  (define (reveal! tree n)
    ;; Resolve each ancestor by ID again after a virtual window changes.
    (for-each
      (lambda (parent)
        (let ([p (find-id tree (node-id parent))] [item (find-id tree (node-id n))])
          (when (and p item)
            (let* ([x? (horizontal? p)] [outer (node-bounds p)] [inner (node-bounds item)]
                   [d (- (origin inner x?) (origin outer x?))]
                   [end (+ d (- (span inner x?) (span outer x?)))])
              (cond [(< d 0) (scroll-by! tree p (logical-delta p d))]
                    [(> end 0) (scroll-by! tree p (logical-delta p (min d end)))])))))
      (node-parents n)))
  ;; A modal source is the framework's panel wrapper. Its single content
  ;; child is the application scope even before the first control has focus.
  (define (command-scope tree)
    (and (not (modal-closing? tree))
         (fold-left
           (lambda (scope n)
             (if (and (not (node-inert? n)) (option (node-el n) 'modal-source #f))
                 (car (node-children n)) scope))
           (tree-root tree) (nodes tree))))
  (define (focus-key! tree key)
    (define target #f)
    (define (visit n)
      (unless (node-inert? n)
        (when (and (control? n) (equal? (node-key n) key) (available? n))
          (set! target (if target 'ambiguous n)))
        (for-each visit (node-children n))))
    (let ([scope (and key (command-scope tree))])
      (when scope (visit scope)))
    (and target (not (eq? target 'ambiguous))
         (begin
           (reveal! tree target)
           (let ([live (find-id tree (node-id target))])
             (and (available? live) (autofocus-visible? live)
                  (begin (focus! tree live) #t))))))
  (define (route-shortcut tree chord)
    (define key (chord-key chord))
    (define focus (focused tree))
    (define (binding n)
      (and (available? n)
           (or (assoc key (option (node-el n) 'shortcuts '()))
               (assoc key (option (node-el n) 'inherited-shortcuts '())))))
    ;; Walk just the focus path on the way back. A matching local binding
    ;; consumes repeats even if only an ancestor opted into them.
    (define (search n)
      (and (not (node-inert? n))
           (let ([found (or (eq? n focus) (exists search (node-children n)))])
             (and found (if (pair? found) found (or (binding n) #t))))))
    (and (not (e:preedit (tree-editor tree)))
         (not (and focus (eq? (node-role focus) 'field)))
         (let* ([scope (command-scope tree)]
                [entry (and scope (if focus (search scope) (binding scope)))])
           (and (pair? entry) (or (cadr entry) (not (memq 'repeat chord)))
                (caddr entry)
                (begin (tree-keyboard?-set! tree #t) (caddr entry))))))
  (define (traverse! tree backwards?)
    (let* ([items (filter (lambda (n) (and (control? n) (available? n))) (nodes tree))]
           [items (if backwards? (reverse items) items)]
           [tail (memq (focused tree) items)]
           [next (cond [(and tail (pair? (cdr tail))) (cadr tail)]
                       [(find visible? items) => values]
                       [(pair? items) (car items)] [else #f])])
      (focus! tree next)
      (when next (reveal! tree next))))
  (define (activate n)
    (and (available? n) (memq (node-role n) '(button checkbox switch radio choice))
         (option (node-el n) 'action #f)))
  (define (slider-tick n value)
    (let* ([range (node-range n)] [low (car range)] [high (cadr range)] [step (caddr range)]
           [v (cond [(<= value low) low] [(>= value high) high]
                    [else (min high (+ low (* step (exact (floor (+ 1/2 (/ (- value low) step)))))))])])
      v))
  (define (slider-set n value)
    (let ([v (slider-tick n value)])
      (and (not (= (node-value n) v)) ((option (node-el n) 'action #f) v))))
  (define (slider-pointer n x up? dragged?)
    (let* ([track (slider-track n)] [width (l:width track)] [range (node-range n)]
           [low (car range)] [high (cadr range)])
      (and (positive? width)
           (let* ([p (/ (- x (l:x track)) width)]
                  [locate (option (node-el n) 'slider-mapping #f)]
                  [value (if locate (locate n (- x (l:x (node-bounds n))))
                             (+ low (* (- high low) (if (eq? (node-direction n) 'rtl) (- 1 p) p))))]
                  [preview (option (node-el n) 'preview #f)])
             (when (and locate (not (finite-real? value)))
               (error 'slider-mapping "locator must return a finite real value" value))
             ;; Preview may already be reflected in the controlled value.
             ;; The final change must still fire once when the pointer lifts.
             (if (and preview dragged?)
                 ((if up? (option (node-el n) 'action #f) preview) (slider-tick n value))
                 (slider-set n value))))))
  (define (slider-step n key)
    (let* ([range (node-range n)] [low (car range)] [high (cadr range)] [step (caddr range)]
           [v (node-value n)] [dir (if (eq? (node-direction n) 'rtl) -1 1)])
      ;; A partial last step still reaches the endpoint. From there, go
      ;; back to the last tick, even for an inexact step such as 0.1.
      (define (by count)
        (let* ([units (/ (- v low) step)] [nearest (round units)]
               [k (if (< (abs (- units nearest)) 1e-9) nearest
                      ((if (positive? count) floor ceiling) units))])
          (+ low (* step (+ (exact k) count)))))
      (slider-set n
        (case key
          [(home) low] [(end) high]
          [(up page-forward) (by 1)] [(down page-backward) (by -1)]
          [(left) (by (- dir))] [(right) (by dir)]
          [(page-down) (by -10)] [(page-up) (by 10)]
          [else (by (if (= v high) -1 1))]))))
  ;; Navigation is local to the nearest mounted group, even when two
  ;; instances of the same component use identical child keys.
  (define (navigation-group tree n)
    (and (tree-root tree)
      (let find ([item (tree-root tree)] [scope #f])
        (let ([scope (if (option (node-el item) 'navigation #f) item scope)])
          (if (eq? item n) scope
              (exists (lambda (child) (find child scope)) (node-children item)))))))
  (define (group-move tree group n key)
    (define mode (car (option (node-el group) 'navigation #f)))
    (define (collect item tail)
      (cond [(and (not (eq? item group)) (option (node-el item) 'navigation #f)) tail]
            [(and (control? item) (available? item)) (cons item tail)]
            [else (fold-right collect tail (node-children item))]))
    (let* ([back? (or (eq? key 'up) (eq? key (if (eq? (node-direction n) 'rtl) 'right 'left)))]
           [items (collect group '())]
           [order (if back? (reverse items) items)] [tail (memq n order)]
           [next (and tail (if (pair? (cdr tail)) (cadr tail) (car order)))])
      (and next (not (eq? next n))
           (begin (focus! tree next) (reveal! tree next)
                  (and (eq? mode 'select) (activate next))))))
  (define (radio-move tree n key)
    (let* ([group (option (node-el n) 'radio-group #f)]
           [choices (filter (lambda (item)
                              (and (eq? (node-role item) 'radio) (available? item)
                                   (equal? group (option (node-el item) 'radio-group #f))))
                            (nodes tree))]
           [back? (or (eq? key 'up) (eq? key (if (eq? (node-direction n) 'rtl) 'right 'left)))]
           [items (if back? (reverse choices) choices)]
           [tail (memq n items)]
           [next (and tail (if (pair? (cdr tail)) (cadr tail) (car items)))])
      (and next (not (eq? n next))
           (begin (focus! tree next) (reveal! tree next) (activate next)))))
  (define (gesture n event)
    (let ([handler (and n (option (node-el n) 'gestures #f))])
      (and handler (handler event))))

  ;; The host supplies pixel hit testing and visual movement. Headless
  ;; callers can pass logical indices directly with select/place events.
  (define field-hit (make-parameter #f))
  (define field-move (make-parameter (lambda (tree n key) #f)))
  (define (edit! tree n key payload extend?)
    (define ed (tree-editor tree))
    (sync-editor! tree n #f)
    (cond
      ;; The IME owns candidate navigation and deletion until it commits
      ;; or cancels. Some keyboards also deliver the physical key event.
      [(and (e:preedit ed) (memq key '(enter submit left right up down home end
                                       document-start document-end backspace delete))) #f]
      [(and (memq key '(enter submit)) (or (eq? key 'submit) (not (node-multiline? n))))
       (and (or (not (node-error n)) (option (node-el n) 'form-submit #f))
            (begin (focus! tree #f) (option (node-el n) 'submit #f)))]
      [(eq? key 'select) (e:select! ed (car payload) (cadr payload))]
      [else
       (let* ([visual (and (memq key '(left right up down home end))
                           ((field-move) tree n
                            (if (and (not extend?) (not (= (e:anchor ed) (e:cursor ed)))
                                     (memq key '(left right)))
                                (if (eq? key 'left) 'collapse-left 'collapse-right) key)))]
              [next (if visual (e:command! ed 'place visual extend?)
                        (e:command! ed key payload extend?))])
         (and next ((option (node-el n) 'action #f) next)))]))

  (define (drag-viewport! tree p n viewport x y time up?)
    (define x? (horizontal? viewport))
    (define lane (node-lane viewport))
    (define starting? (not (tree-dragging tree)))
    (define prior (if (eqv? (node-id viewport) (car p)) (list-ref p 6) 0))
    (when starting?
      (s:grab! lane (if x? (logical-delta viewport (cadr p)) (caddr p)) (list-ref p 4))
      (tree-dragging-set! tree (node-id viewport))
      ;; Transfer capture to the viewport before its original child unmounts.
      (tree-capture-set! tree
        (list (node-id viewport) (cadr p) (caddr p) #t (list-ref p 4) #f prior))
      (focus! tree #f))
    (s:drag! lane (if x? (logical-delta viewport x) y) time (reduced-motion? tree))
    (when up?
      (s:release! lane time (reduced-motion? tree)
                  (if (< (- time (list-ref p 4)) .25) prior 0))
      (tree-dragging-set! tree #f)
      (tree-capture-set! tree #f))
    (refresh-scroll! tree)
    (and starting? (not (eq? n viewport)) (gesture n '(cancel))))
  ;; A hit on a selection handle carries the opposite endpoint as
  ;; anchor. Keep it even when the dragged endpoint crosses that anchor.
  (define (begin-selection! tree n x y previous)
    (and (field-hit) (eq? n (focused tree)) (eq? (node-role n) 'field)
         (begin
           ;; An unfocused field shows its first line, even when the
           ;; initial keyboard caret would be at the end of the document.
           (unless (eq? n previous) (e:select! (tree-editor tree) 0 0))
           (let ([pos ((field-hit) tree n x y #t)])
             (when (integer? (e:index-of pos)) (e:select! (tree-editor tree) (e:index-of pos) pos))
             (e:index-of pos)))))
  (define (select-word! ed pos)
    (define s (e:value ed))
    (define n (string-length s))
    (define (space? j) (char-whitespace? (string-ref s j)))
    (let* ([i (if (and (positive? pos) (or (= pos n) (space? pos))) (- pos 1) pos)]
           [a (let loop ([i i])
                (if (or (zero? i) (space? (- i 1))) i (loop (- i 1))))]
           [b (let loop ([i i]) (if (or (= i n) (space? i)) i (loop (+ i 1))))])
      (e:select! ed a b)))
  (define (pointer! tree kind x y time)
    (define hit (target tree x y))
    (define p (tree-capture tree))
    (define thumb (tree-thumb tree))
    (define edge (and (eq? kind 'down) (not p) (not thumb) (tree-pointer tree) (edge-at hit x y)))
    (cond
      [edge (grab-thumb! tree edge x y) #f]
      [thumb
       (when (memq kind '(move up))
         (move-thumb! tree (find-id tree (car thumb)) x y)
         (when (eq? kind 'up)
           (tree-thumb-set! tree #f)
           (tree-pointer-set! tree (list x y))
           (refresh-hover! tree)))
       #f]
      [else (case kind
      [(down)
       (unless p
         (let* ([previous (focused tree)]
                [coasting (find (lambda (n) (s:moving? (node-lane n))) (chain hit))]
                [prior (if coasting (s:momentum (node-lane coasting)) 0)])
           (when coasting
             (s:settle! (node-lane coasting))
             (refresh-scroll! tree))
           ;; A pointer action inside an active editor keeps its IME session.
           (unless (and previous hit (not coasting) (eq? 'field (node-role previous))
                        (let inside? ([n previous])
                          (or (eq? n hit) (exists inside? (node-children n)))))
             (focus! tree (and (not coasting) hit (control? hit) hit)))
           (when hit (tree-capture-set! tree
                       (list (node-id (or coasting hit)) x y #f time
                             (and (not coasting)
                                  (let ([pt (unproject hit x y)])
                                    (parameterize ([painting-panel? #t])
                                      (begin-selection! tree hit (car pt) (cdr pt) previous))))
                             prior)))))
       #f]
      [(move up)
       (and p
         (let* ([n (find-id tree (car p))]
                [dx (- x (cadr p))] [dy (- y (caddr p))]
                [drag? (or (cadddr p) (> (+ (* dx dx) (* dy dy)) 64)
                           ;; A press near the boundary can leave the button
                           ;; without ever crossing the general drag threshold.
                           (and n (eq? (node-role n) 'button) (not (eq? n hit))))]
                [held? (>= (- time (list-ref p 4)) .5)]
                [x? (> (abs dx) (abs dy))]
                [selection-start (and (pair? (list-tail p 5)) (list-ref p 5))]
                [viewport (or (find-id tree (tree-dragging tree))
                              (and drag? (not (cadddr p)) (not (pair? selection-start))
                                   (not (and selection-start (or x? held?)))
                                   (not (and n x? (eq? (node-role n) 'slider)))
                                   (pick-axis (chain n) x? (- (if x? dx dy)))))])
           (cond
             [viewport (drag-viewport! tree p n viewport x y time (eq? kind 'up))]
             [(and (eq? kind 'up) (not drag?) (eq? n hit) (available? n)
                   (option (node-el n) 'on-point #f))
              => (lambda (handler)
                   (tree-capture-set! tree #f)
                   (parameterize ([painting-panel? #t])
                     (apply handler n (point-in n x y))))]
             [(and (available? n) (eq? (node-role n) 'slider))
              (cond [(eq? kind 'up) (tree-capture-set! tree #f)]
                    [(and drag? (not (cadddr p)))
                     (tree-capture-set! tree (list (car p) (cadr p) (caddr p) #t (list-ref p 4)))])
              (and (or (eq? kind 'up) drag?)
                   (parameterize ([painting-panel? #t])
                     (slider-pointer n (car (unproject n x y)) (eq? kind 'up) drag?)))]
             [(and selection-start (eq? n (focused tree)) (or drag? held?))
              (tree-capture-set! tree
                (and (eq? kind 'move) (list (car p) (cadr p) (caddr p) drag? (list-ref p 4) selection-start)))
              (let* ([ed (tree-editor tree)] [pt (unproject n x y)]
                     [pos (and (field-hit) (parameterize ([painting-panel? #t])
                                             ((field-hit) tree n (car pt) (cdr pt) #f)))]
                     [anchor (if (pair? selection-start) (cdr selection-start) selection-start)]
                     [len (string-length (e:value ed))])
                (cond [drag? (when pos (e:select! ed (min len anchor) (if (pair? pos) (car pos) pos)))]
                      [(and (eq? kind 'up) (integer? selection-start)) (select-word! ed (min len anchor))]))
              #f]
             [(eq? kind 'move)
              (and drag?
                   (begin
                     (tree-capture-set! tree (list (car p) (cadr p) (caddr p) #t (list-ref p 4)))
                     (gesture n (list 'drag x y dx dy))))]
             [else
              (tree-capture-set! tree #f)
              (cond [drag? (gesture n (list 'drag-end x y dx dy))]
                    [(not (eq? n hit)) #f]
                    [(and held? (option (node-el n) 'gestures #f))
                     (gesture n (list 'long-press x y))]
                    [else (or (activate n) (gesture n (list 'tap x y)))])])))]
      [else #f])]))

  ;; The host allocates IDs for active device/finger pairs. Each owner is
  ;; a stable node id. Never retain a view, user closure or old model here.
  (define-record-type finger
    (fields id device owner (mutable mode) (mutable x) (mutable y) (mutable peer)))
  (define (owner tree f)
    (let ([n (and (finger-owner f) (find-id tree (finger-owner f)))])
      (and (available? n) (not (departing? n)) n)))
  (define (touch-handler n key)
    (and n (option (node-el n) key #f)))
  (define (raw-touch tree f phase)
    (let* ([n (owner tree f)] [handler (touch-handler n 'on-touch)])
      (and handler (apply handler phase (finger-id f) (point-in n (finger-x f) (finger-y f))))))
  (define (contact-by-id tree id)
    (find (lambda (f) (= id (finger-id f))) (tree-fingers tree)))
  (define (pinch-change tree f other x y)
    (let* ([n (owner tree f)] [handler (touch-handler n 'on-pinch)])
      (and handler
        (let* ([a (point-in n (finger-x f) (finger-y f))]
               [b (point-in n (finger-x other) (finger-y other))]
               [c (point-in n x y)]
               [before (distance a b)] [after (distance c b)])
          ;; Ignore degenerate distances. Each movement rebases both centers
          ;; in the current transform, even if a panel moved between samples.
          (and (>= before 2) (>= after 2)
               (handler (/ after before)
                 (* .5 (+ (car a) (car b))) (* .5 (+ (cadr a) (cadr b)))
                 (* .5 (+ (car c) (car b))) (* .5 (+ (cadr c) (cadr b)))))))))
  (define (distance a b)
    (let ([x (- (car a) (car b))] [y (- (cadr a) (cadr b))])
      (sqrt (+ (* x x) (* y y)))))
  (define (begin-contact tree id device x y time fallback)
    (let* ([active (tree-fingers tree)] [n (target tree x y)]
           [raw (touch-handler n 'on-touch)]
           [pinch? (touch-handler n 'on-pinch)]
           [prior (and pinch?
                    (find (lambda (p)
                            (and (= device (finger-device p))
                                 (eqv? (node-id n) (finger-owner p))
                                 (memq (finger-mode p) '(single waiting pair)))) active))]
           [mate (and prior (not (eq? (finger-mode prior) 'pair)) prior)]
           [mode (cond [raw 'raw] [mate 'pair] [(null? active) 'single]
                       [(and pinch? (not prior)) 'waiting] [else 'ignore])]
           [f (make-finger id device (and n (node-id n)) mode x y #f)])
      (tree-fingers-set! tree (cons f active))
      (case mode
        [(raw) (raw-touch tree f 'down)]
        [(single) (fallback (list 'touch-down x y time))]
        [(pair)
         (let ([cancel? (eq? (finger-mode mate) 'single)])
           (finger-mode-set! mate 'pair)
           (finger-peer-set! mate id)
           (finger-peer-set! f (finger-id mate))
           ;; Cancel the old scrub/press or settle an ancestor that took a drag.
           ;; Neither remaining release may activate the one-finger control.
           (and cancel? (fallback '(cancel-pointer))))]
        [else #f])))
  (define (contact-input! tree event fallback)
    ;; Preserve each raw motion in order. Never batch a slider, gesture or
    ;; pinch. At most 32 samples can delay the next draw, even under load.
    (let ([more (next-motion)])
      (if (and more (raw-contacts? tree))
          (parameterize ([next-motion #f])
            (let loop ([event event] [left 31] [out '()])
              (let* ([result (route-contact! tree event fallback)]
                     [next (and (positive? left) (eq? (car event) 'contact-move) (more))])
                (cond [next (loop next (- left 1) (cons result out))]
                      [(null? out) result]
                      [else (collect-input (reverse (cons result out)))]))))
          (route-contact! tree event fallback))))
  (define (route-contact! tree event fallback)
    (unless (and (list? event) (memv (length event) '(5 6))
                 (integer? (cadr event)) (exact? (cadr event)) (>= (cadr event) 0)
                 (for-all (lambda (v) (and (real? v) (finite? v))) (list-head (cddr event) 3))
                 (or (= (length event) 5) (and (integer? (list-ref event 5)) (exact? (list-ref event 5)))))
      (error 'input! "expected a contact id, x, y, seconds and optional device id" event))
    (let* ([kind (car event)] [id (cadr event)] [x (caddr event)] [y (cadddr event)]
           [time (list-ref event 4)] [device (if (pair? (list-tail event 5)) (list-ref event 5) 0)]
           [f (contact-by-id tree id)] [cancel? (eq? kind 'contact-cancel)]
           [move? (eq? kind 'contact-move)])
      (cond
        [(eq? kind 'contact-down)
         (and (not f) (< (length (tree-fingers tree)) 16)
              (begin-contact tree id device x y time fallback))]
        [(or (not f) (not (= device (finger-device f)))) #f]
        [else
         (unless move? (tree-fingers-set! tree (remq f (tree-fingers tree))))
         (case (finger-mode f)
           [(pair)
            (let ([other (contact-by-id tree (finger-peer f))])
              (cond [(not other) #f]
                    [(not move?) (finger-mode-set! other 'ignore) #f]
                    [else
                     (let ([message (pinch-change tree f other x y)])
                       (finger-x-set! f x) (finger-y-set! f y) message)]))]
           [else
            (unless cancel? (finger-x-set! f x) (finger-y-set! f y))
            (case (finger-mode f)
              [(raw) (raw-touch tree f (cond [move? 'move] [cancel? 'cancel] [else 'up]))]
              [(single) (fallback (cond [cancel? '(cancel-pointer)]
                                   [move? (list 'move x y time)] [else (list 'up x y time)]))]
              [else #f])])])))
  (define (input-messages result)
    (cond [(input-batch? result) (input-batch-events result)]
          [result (list result)] [else '()]))
  (define (cancel-all! tree event)
    (let ([pending (tree-fingers tree)])
      (tree-fingers-set! tree '())
      (if (null? pending) (pointer-input! tree event)
          (let ([out '()])
            (for-each (lambda (f)
              (when (eq? (finger-mode f) 'raw)
                (let ([result (raw-touch tree f 'cancel)])
                  (when result (set! out (cons result out)))))) pending)
            (collect-input (cons (pointer-input! tree event) out))))))
  (define (input! tree event)
    (case (car event)
      [(shortcut) (route-shortcut tree (cdr event))]
      [(contact-down contact-move contact-up contact-cancel)
       (contact-input! tree event (lambda (e) (pointer-input! tree e)))]
      [(pinch)
       (let* ([x (cadr event)] [y (caddr event)] [factor (cadddr event)]
              [n (target tree x y)] [handle (touch-handler n 'on-pinch)])
         (and handle (real? factor) (finite? factor) (> factor 0)
              (let ([p (point-in n x y)]) (handle factor (car p) (cadr p) (car p) (cadr p)))))]
      [(blur cancel) (cancel-all! tree event)]
      [else (pointer-input! tree event)]))

  ;; Consume normalized input. Return a single application message or #f.
  ;; The host compares interaction state to decide whether to repaint.
  (define (pointer-input! tree event)
    (define kind (car event))
    (define n (focused tree))
    (define p (tree-capture tree))
    (case kind
      [(down touch-down move) (tree-contact-set! tree (list (cadr event) (caddr event)))]
      [(up blur cancel cancel-pointer) (tree-contact-set! tree #f)])
    (case kind
      [(touch-down)
       (tree-mouse-set! tree #f)
       (tree-pointer-set! tree #f)
       (refresh-hover! tree)
       (tree-keyboard?-set! tree #f)]
      [(down blur) (tree-keyboard?-set! tree #f)]
      [(key) (tree-keyboard?-set! tree #t)])
    (case kind
      [(touch-down) (apply pointer! tree 'down (cdr event))]
      [(down move up)
       (when (or (eq? kind 'down) (tree-mouse tree))
         (tree-mouse-set! tree (list (cadr event) (caddr event)))
         (when (and (eq? kind 'up) (tree-pointer tree) (pointer-owner tree))
           (tree-pointer-set! tree (tree-mouse tree))
           (refresh-hover! tree)))
       (apply pointer! tree kind (cdr event))]
      [(hover)
       (tree-mouse-set! tree (cdr event))
       (tree-pointer-set! tree (cdr event))
       (refresh-hover! tree) #f]
      [(wheel)
       (let ([args (cddr event)])
         (wheel! tree (cadr event) (if (null? args) 0 (car args))
                 (if (and (pair? args) (pair? (cdr args))) (cdr args) (tree-pointer tree))))]
      [(cancel blur cancel-pointer)
       (tree-thumb-set! tree #f)
       (tree-edge-set! tree #f)
       (tree-mouse-set! tree #f)
       (tree-pointer-set! tree #f)
       (for-each (lambda (n) (s:settle! (node-lane n))) (tree-scrolls tree))
       (tree-dragging-set! tree #f)
       (when (pair? (tree-scrolls tree)) (refresh-scroll! tree))
       (tree-capture-set! tree #f)
       (tree-hover-set! tree #f)
       (e:command! (tree-editor tree) 'compose "" #f)
       (and p
            (let* ([item (find-id tree (car p))]
                   [preview (and item (cadddr p) (option (node-el item) 'preview #f))])
              (if preview (preview #f) (gesture item '(cancel)))))]
      [(set-text set-selection)
       (let ([item (find-id tree (cadr event))])
         (and (available? item) (visible? item) (eq? (node-role item) 'field)
              (not (eq? (node-input-mode item) 'password))
              (case kind
                [(set-text)
                 (and (string? (caddr event))
                      (begin (tree-keyboard?-set! tree #t)
                             (focus! tree item) (edit! tree item 'replace-all (caddr event) #f)))]
                [else
                 (let ([a (caddr event)] [b (cadddr event)] [s (raw-value item)])
                   (and (fixnum? a) (fixnum? b) (<= 0 a b (string-length s))
                        (or (null? (cddddr event)) (equal? s (list-ref event 4)))
                        (begin (tree-keyboard?-set! tree #t)
                               (focus! tree item) (edit! tree item 'select (list a b) #f))))])))]
      [(activate focus page-forward page-backward set-progress scroll-percent)
       (let ([item (find-id tree (cadr event))])
         (and (available? item) (visible? item)
           (cond
             [(eq? kind 'scroll-percent)
              (when (and (scrollable? item) (finite-real? (caddr event)) (<= 0 (caddr event) 100))
                (scroll-to! tree item (* (scroll-limit item) (/ (caddr event) 100))))
              #f]
             [(and (eq? (node-role item) 'slider) (not (eq? kind 'focus)))
              (focus! tree item)
              (if (eq? kind 'set-progress)
                  (and (finite-real? (caddr event)) (slider-set item (caddr event)))
                  (slider-step item kind))]
             [(eq? kind 'set-progress) #f]
             [(scrollable? item)
              (case kind
                [(page-forward) (page! tree item 1)]
                [(page-backward) (page! tree item -1)]
                [(activate) (page! tree item (if (can-scroll? item 1) 1 -1))]
                [else (focus! tree item)])
              #f]
             [(and (control? item) (memq kind '(activate focus)))
              (tree-keyboard?-set! tree #t)
              (focus! tree item)
              (and (eq? kind 'activate) (activate item))]
             [else #f])))]
      [(key)
       (case (cadr event)
         [(tab backtab) (traverse! tree (eq? 'backtab (cadr event))) #f]
         [(escape) (if (e:preedit (tree-editor tree))
                       (e:command! (tree-editor tree) 'compose "" #f)
                       (or (group-dismiss tree) (begin (focus! tree #f) (back-message tree))))]
         [else
          (cond [(and (available? n) (eq? (node-role n) 'slider)
                      (memq (cadr event) '(left right up down page-up page-down home end enter space)))
                 (slider-step n (cadr event))]
                [(and (available? n) (eq? (node-role n) 'radio)
                      (option (node-el n) 'radio-group #f)
                      (memq (cadr event) '(left right up down)))
                 (radio-move tree n (cadr event))]
                [(and (available? n)
                      (memq (cadr event) (if (eq? (node-role n) 'field) '(up down) '(left right up down)))
                      (navigation-group tree n))
                 => (lambda (group) (group-move tree group n (cadr event)))]
                [(and (available? n) (not (eq? (node-role n) 'field)) (move-item! tree n (cadr event))) #f]
                [(and (memq (cadr event) '(left right up down page-up page-down home end))
                      (or (not n) (not (eq? (node-role n) 'field))
                          (memq (cadr event) '(page-up page-down))))
                 (key-scroll! tree n (cadr event))]
                [(not n) #f]
                [(eq? (node-role n) 'field) (edit! tree n (cadr event) #f (memq 'shift (cddr event)))]
                [(memq (cadr event) '(enter space)) (activate n)]
                [else #f])])]
      [(compose text paste select place)
       (and n (eq? (node-role n) 'field)
            (edit! tree n kind (if (or (eq? kind 'select)
                                       (and (eq? kind 'compose) (pair? (cddr event))))
                                   (cdr event) (cadr event))
                   (memq 'shift (cddr event))))]
      [else (error 'input! "unknown UI event" event)]))

  (bind-tree! with
              (lambda (n key)
                (if (eq? key 'origin)
                    (map cdr (filter (lambda (p) (eq? (car p) key)) (element-options (node-el n))))
                    (option (node-el n) key #f)))
              (lambda (el) (and (element? el) (option el 'origin #f)))
              (lambda (n) (constraint (node-el n) (node-theme n) (l:width (node-bounds n))))))
