#lang racket/base

;; Running another program: explicit arguments, separate stdout and stderr, a
;; timeout, bounded output and cleanup.  Written for Racket 9.3 on Unix (it uses
;; /bin/kill); needs rackunit to test.
;;
;; Common mistakes:
;;  - `system` takes a shell string; arguments with spaces or quotes break it.
;;    `system*` and `subprocess` pass each argument through unchanged.
;;  - Reading output only after the process exits deadlocks once a pipe fills.
;;  - A module prints every non-void value at its top level, including inside
;;    `(module+ main ...)`: `write-string` returns a count, so wrap it in `void`.
;;  - `subprocess` does not search PATH: use `find-executable-path`.
;;  - A child of your child can hold the pipes open after it exits, so the
;;    timeout must cover reading the output, and cleanup must kill the group.
;;  - `subprocess-kill` and custodian shutdown do not reach a process group whose
;;    leader has already exited.
;;
;; Limits:
;;  - A program that cannot be executed gives status 1 and a message on stderr,
;;    not an exception.
;;  - Output is decoded as UTF-8 (bad bytes are replaced), so keep bytes instead
;;    for binary data.
;;  - A background child that closes both pipes is left running when the run
;;    otherwise finishes in time.

(provide (struct-out result) run)

;; status is #f when the run timed out.  truncated? means output past the limit
;; was read and thrown away.
(struct result (status stdout stderr timed-out? truncated?) #:transparent)

;; Drain `in` to the end, keeping at most `limit` bytes.
(define (copy-bounded in out limit on-truncate)
  (define buffer (make-bytes 4096))
  (let loop ([kept 0])
    (define n (read-bytes-avail! buffer in))
    (unless (eof-object? n)
      (define keep (min n (- limit kept)))
      (write-bytes buffer out 0 keep)
      (when (< keep n) (on-truncate))
      (loop (+ kept keep)))))

;; `limit` is in bytes, for each of stdout and stderr.
(define (run program
             #:timeout [seconds 30]
             #:limit [limit (* 10 1024 1024)]
             . args)
  (define custodian (make-custodian))
  (define out (open-output-bytes))
  (define err (open-output-bytes))
  (define truncated? #f)
  (define (note-truncation) (set! truncated? #t))
  (define (text port)
    (bytes->string/utf-8 (get-output-bytes port) #\uFFFD))
  (dynamic-wind
   void
   (lambda ()
     ;; The child leads its own process group.  Shutting the custodian down
     ;; closes the ports and kills a child that is still running.
     (parameterize ([current-custodian custodian]
                    [current-subprocess-custodian-mode 'kill]
                    [subprocess-group-enabled #t])
       (define-values (process child-out child-in child-err)
         (apply subprocess #f #f #f program args))
       (close-output-port child-in) ; no interactive input
       (define readers
         (list (thread (lambda ()
                         (copy-bounded child-out out limit note-truncation)))
               (thread (lambda ()
                         (copy-bounded child-err err limit note-truncation)))))
       ;; One thread waits for everything, so one relative timeout covers it and
       ;; no clock arithmetic is needed.
       (define waiter
         (thread (lambda ()
                   (subprocess-wait process)
                   (for-each thread-wait readers))))
       (define finished? (and (sync/timeout seconds waiter) #t))
       (unless finished?
         ;; Reaches descendants even if the child itself has exited.
         (define-values (killer k-out k-in k-err)
           (subprocess #f #f #f "/bin/kill" "-KILL"
                       (format "-~a" (subprocess-pid process))))
         (subprocess-wait killer))
       (result (and finished? (subprocess-status process))
               (text out)
               (text err)
               (not finished?)
               truncated?)))
   (lambda () (custodian-shutdown-all custodian))))

(module+ main
  (define git (find-executable-path "git"))
  (unless git
    (eprintf "git not found\n")
    (exit 127))
  (define r (run git "--version"))
  (void (write-string (result-stdout r))
        (write-string (result-stderr r) (current-error-port)))
  (exit (or (result-status r) 124)))

(module+ test
  (require rackunit
           racket/file)
  ;; The child is Racket itself; the last tests also need /bin/sh (Unix).
  (define racket (find-executable-path (find-system-path 'exec-file)))
  (define (child code . args)
    (apply run racket "-l" "racket/base" "-e" code args))
  ;; Run `thunk`, returning its result and how many seconds it took.
  (define (timed thunk)
    (define start (current-inexact-monotonic-milliseconds))
    (define value (thunk))
    (values value (/ (- (current-inexact-monotonic-milliseconds) start) 1000)))

  (check-equal? (child "(display 1)") (result 0 "1" "" #f #f))
  (check-equal? (child "(eprintf \"bad\") (exit 3)") (result 3 "" "bad" #f #f))
  ;; One argument stays one argument, with no shell expansion.
  (check-equal?
   (result-stdout (child "(write (current-command-line-arguments))" "a b" "$HOME"))
   "#(\"a b\" \"$HOME\")")
  ;; More output than a pipe buffers, all kept or cut at the limit.
  (define big "(display (make-string 1000000 #\\x))")
  (check-equal? (string-length (result-stdout (child big))) 1000000)
  (define cut (run racket #:limit 10 "-l" "racket/base" "-e" big))
  (check-equal? (result-stdout cut) "xxxxxxxxxx")
  (check-true (result-truncated? cut))
  (check-equal? (result-status cut) 0)

  ;; A running child is stopped near the deadline, not waited for.
  (define-values (slow slow-seconds)
    (timed (lambda () (run racket #:timeout 1 "-e" "(sleep 30)"))))
  (check-true (result-timed-out? slow))
  (check-true (< slow-seconds 15))

  ;; The child exits at once; its own child holds the pipes and would create a
  ;; file later.  The timeout must kill it first.
  (define directory (make-temporary-file "run~a" 'directory))
  (define marker (build-path directory "survived"))
  (define orphan
    (run "/bin/sh" #:timeout 1 "-c" "(sleep 3; : > \"$1\") & exit 0" "sh"
         (path->string marker)))
  (check-true (result-timed-out? orphan))
  (sleep 4)
  (check-false (file-exists? marker))
  (delete-directory/files directory))
