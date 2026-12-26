(library (test-service)
  (export mount)
  (import (chezscheme) (prefix (moi view) view/))
  (define (mount owner) (view/native-service 'device "test-echo" "hello" owner)))
