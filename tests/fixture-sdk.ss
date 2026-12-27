;; Instrument only a disposable copy. Use the working tree for tracked files
;; so the same suite can measure changes before committing them.
(define (patch file from to)
  (let ([s (text file)]) (ensure (find-at s from) "Missing fixture anchor ~s in ~a" from file)
    (save file (replace s from to))))
(define (shorten-android-staging! gradle)
  (patch gradle "buildStagingDirectory new File(outputDir, 'cxx/platforms')"
         "buildStagingDirectory rootProject.file('../../c/' + metadata.id.tokenize('.').last() + '-' + providers.gradleProperty('moiRenderer').getOrElse('app'))"))
(define (copy-fixture-sdk clone)
  (let ([files (ok "git" "ls-files" "-z" "--" "platforms" "scheme" "tools" "registry" "assets"
                   "VERSION" "LICENSE" "UNICODE-LICENSE.txt" "moi" "moi.cmd")])
    (for-each (lambda (f) (copy (under root f) (under clone f))) (filter nonempty? (split files "\x0;")))))
