(library (contacts)
  (export inject!)
  (import (chezscheme))
  (define inject! (foreign-procedure "contacts_inject" () int)))
