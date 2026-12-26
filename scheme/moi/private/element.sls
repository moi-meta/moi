(library (moi private element)
  (export element? element-key element-kind element-options element-children element-dynamic? element-paragraph?
          make-element option with compact root-viewport)
  (import (chezscheme))

  ;; Elements are values. Modifiers return a new description so a shared
  ;; subtree can be used in several places without sharing interaction state.
  ;; Keep both subtree hints in the same word. Even single-line apps
  ;; allocate an element for every modifier during reconciliation.
  (define-record-type (element new-element element?)
    (fields key kind options children hints))
  (define memo-bit 1)
  (define paragraph-bit 2)
  (define (element-dynamic? el) (not (fxzero? (fxand memo-bit (element-hints el)))))
  (define (element-paragraph? el) (not (fxzero? (fxand paragraph-bit (element-hints el)))))
  (define (make-element key kind options children)
    (define nested
      (let loop ([xs children] [bits 0])
        (if (or (null? xs) (fx= bits (fxior memo-bit paragraph-bit))) bits
            (loop (cdr xs) (fxior bits (element-hints (car xs)))))))
    (new-element key kind options children
      (case kind
        [(memo) memo-bit]
        [(label) (if (assq 'paragraph options) paragraph-bit 0)]
        [(inset surface row column stack) nested]
        [else (fxand nested memo-bit)])))

  (define (option el key default)
    (let ([entry (assq key (element-options el))]) (if entry (cdr entry) default)))
  (define (with el key value)
    (make-element (element-key el) (element-kind el)
      (cons (cons key value) (element-options el)) (element-children el)))

  ;; Compound controls should take the height of their children, like a
  ;; single field or button. Generic containers still share surplus space.
  (define (compact el) (with el 'compact #t))

  ;; Only the host knows the physical viewport. A root memo can resolve
  ;; to a modal, so let its modifiers follow the resolved element.
  (define (root-viewport el screen)
    (if (or (option el 'modal #f) (eq? (element-kind el) 'memo))
        (with el 'root-viewport screen) el)))
