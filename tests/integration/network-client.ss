;; Run the package's loopback fixture in the release process, including on
;; Android. Never publish the peer or add its bindings to the client package.
(ensure (option 'source) "Supply --source path/to/moi-network")
(load "tests/probe-release.ss")
(when (and mobile? (not serial)) (temporary-android-key!))
(define checkout (absolute (option 'source)))
(define archive (built (moi "publish" checkout "--output" temp)))
(define peer (built (moi "package" (path checkout "tests/peer") "--format" "library" "--output" temp)))
(copy (path checkout "tests/tcp/main.ss") (path app "main.ss"))
(moi "add" archive "--project" app "--target" platform-name "--features" "tcp,cost")
(moi "add" peer "--project" app "--target" platform-name)
(define package (built (moi "build" app "--release" "--target" platform-name)))
(define (report log)
  (has log "NETWORK localhost " "NETWORK hostname-us "
       "NETWORK cost " "NETWORK cancel-ms " "NETWORK stalled-prefix "
       "NETWORK acknowledged-MiB-us " "PASS TCP probe" "first frame")
  (for-each (lambda (line) (when (find-at line "NETWORK ") (printf "~a\n" line)))
            (split log "\n")))
(cond
  [mobile?
   (lacks (aapt "badging" package) "application-debuggable")
   (let ([manifest (aapt "xmltree" package "--file" "AndroidManifest.xml")])
     (has manifest "android.permission.INTERNET" "android.permission.ACCESS_NETWORK_STATE")
     (lacks manifest "android.permission.CHANGE_WIFI_MULTICAST_STATE"))
   (when serial
     (with-apk id package
       (lambda ()
         (let ([pid (launch id)])
           (report (await-log (lambda () (app-log pid)) "PASS TCP probe" "moi: first frame"))))))]
  [else (report (desktop-probe package (lambda (bytes) #t) "PASS TCP probe"))])
