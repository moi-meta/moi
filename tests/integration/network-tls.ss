;; Run the package's loopback fixture in the release process, including on
;; Android. Never publish the peer or add its bindings to the client package.
(ensure (option 'source) "Supply --source path/to/moi-network")
(load "tests/probe-release.ss")
(when (and mobile? (not serial)) (temporary-android-key!))
(define checkout (absolute (option 'source)))
(define archive (built (moi "publish" checkout "--output" temp)))
(define peer (built (moi "package" (path checkout "tests/peer") "--format" "library" "--output" temp)))
(define live? (equal? (getenv "MOI_NETWORK_LIVE") "1"))
(let ([src (text (path checkout "tests/tls/main.ss"))])
  (save (path app "main.ss") (if live? (replace src "(when #f (live-check))" "(live-check)") src)))
(moi "add" archive "--project" app "--target" platform-name "--features" "tls")
(moi "add" peer "--project" app "--target" platform-name)
(define package (built (moi "build" app "--release" "--target" platform-name)))
(define (report log)
  (has log "NETWORK handshake-timeout-ms " "NETWORK handshake-cancel-ms " "PASS TLS probe" "first frame")
  (when live? (has log "NETWORK live "))
  (for-each (lambda (line) (when (find-at line "NETWORK ") (printf "~a\n" line)))
            (split log "\n")))
(cond
  [mobile?
   (lacks (aapt "badging" package) "application-debuggable")
   (let ([manifest (aapt "xmltree" package "--file" "AndroidManifest.xml")])
     (has manifest "android.permission.INTERNET")
     (lacks manifest "android.permission.CHANGE_WIFI_MULTICAST_STATE" "android.permission.ACCESS_NETWORK_STATE"))
   (ensure (> (bytevector-length (entry-bytes package (cat "lib/" abi "/libmoi_tls.so"))) 0) "Missing TLS runtime")
   (when serial
     (with-apk id package
       (lambda ()
         (let ([pid (launch id)])
           (report (await-log (lambda () (app-log pid)) "PASS TLS probe" "moi: first frame"))))))]
  [else (report (desktop-probe package (lambda (bytes) #t) "PASS TLS probe"))])
