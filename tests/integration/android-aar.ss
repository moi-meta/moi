;; Build a real library outside the plugin and the SDK. No vendor downloads,
;; Gradle plugin or published test coordinate is needed.
(load "tests/probe-release.ss")
(load "tests/fixture-sdk.ss")
(ensure mobile? "Choose --target x86_64 or arm64-v8a")
(unless serial (temporary-android-key!))
(define fixture "tests/fixtures/aar")
(define clone (tmp "sdk"))
(define classes (tmp "classes"))
(define payload (tmp "payload"))
(define repo (path clone "test-repo/org/moi/fixture/components/1.0.0"))
(define artifact (path repo "components-1.0.0.aar"))
(define lock (path app "moi-lock" (cat "android-release-" abi ".json")))
(define (archive! dest src)
  (ok (exe (path jdk "bin/jar")) "cf" dest "-C" src "."))
(copy-fixture-sdk clone)
(when windows? (shorten-android-staging! (path clone "platforms/android/app/build.gradle")))
;; Restrict file resolution to the fixture group in the disposable SDK only.
(patch (path clone "platforms/android/settings.gradle") "approved.each { groupId, location ->"
       "exclusiveContent {
            forRepository { maven { url = uri(new File(settingsDir, '../../test-repo')) } }
            filter { includeGroup 'org.moi.fixture' }
        }
        approved.each { groupId, location ->")
(mkdirs classes)
(mkdirs repo)
(copy-tree (path fixture "payload") payload)
(ok (exe (path jdk "bin/javac")) "--release" "8" "-cp" (path android "platforms/android-35/android.jar")
    "-d" classes (path fixture "Parts.java"))
(archive! (path payload "classes.jar") classes)
(archive! artifact payload)
(save (path repo "components-1.0.0.pom")
  "<project><modelVersion>4.0.0</modelVersion><groupId>org.moi.fixture</groupId>
   <artifactId>components</artifactId><version>1.0.0</version><packaging>aar</packaging></project>")
(define (release . options)
  (apply ok scheme "--script" (path clone "tools/moi.ss") "build" app "--release" "--target" abi options))
(define (inspect file included?)
  (define check (if included? has lacks))
  (define manifest (aapt "xmltree" file "--file" "AndroidManifest.xml"))
  (define resources (aapt "resources" file))
  (define dex (bytevector->string (entry-bytes file "classes.dex") (make-transcoder (latin-1-codec))))
  (check manifest "MoiStartup" (cat id ".components") "demo.components.Parts$Label"
         "demo.components.Parts$Ping" "demo.components.Parts$Data")
  (check resources "string/bridge_label" "raw/sample_bridge_token")
  (check dex "vendorEntryPoint" "PASS provider and initializer" "PASS private receiver" "PASS activity and label")
  (lacks resources "Discard this resource")
  (lacks dex "unreachable vendor payload")
  (lacks (aapt "badging" file) "application-debuggable")
  (printf "PASS release ~a AAR ~a\n" abi (if included? "included" "excluded")))
(copy (path fixture "main.moi") (path app "main.moi"))
(let ([zip (built (moi "package" (path fixture "sample-bridge") "--format" "library" "--output" (tmp "vendor")))])
  (moi "add" zip "--project" app "--target" abi))
(release "--write-lock" "--offline")
(for-each (lambda (name)
            (let ([files (ref (ref (read-json lock) name) "sha256")])
              (expect (exists (lambda (key) (equal? (ref files key) (hash-file artifact))) (keys files)))))
          '("releaseCompileClasspath" "releaseRuntimeClasspath"))
(let ([file (built (release "--offline"))])
  (inspect file #t)
  (when serial
    (with-apk id file (lambda ()
      (let* ([pid (launch id)]
             [log (await-log (lambda () (app-log pid)) "moi: first frame" "PASS provider and initializer"
                             "PASS private receiver" "PASS activity and label")])
        (expect (length (split log "PASS provider and initializer")) => 2)
        (display "PASS AAR startup, provider, receiver and activity\n"))))))
;; Keep the dependency installed. Removing the import alone must remove the
;; complete contribution, including stale merged resources from the first build.
(save (path app "main.moi")
      "(import moi)\n(moi/run 0 (fn [model event] model) (fn [model] (moi/clear #x202629)))\n")
(inspect (built (release "--offline")) #f)
