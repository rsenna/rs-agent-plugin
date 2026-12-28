#lang racket/base

;; Running another program: explicit arguments, separate stdout and stderr, a
;; timeout and cleanup.  Written for Racket 9.3 on Unix; needs rackunit to test.
;;
;; Common mistakes:
;;  - `system` takes a shell string; arguments with spaces or quotes break it.
;;    `system*` and `subprocess` pass each argument through unchanged.
;;  - Reading output only after the process exits deadlocks once a pipe fills.
;;  - A module prints every non-void value at its top level, including inside
;;    `(module+ main ...)`: `write-string` returns a count, so wrap it in `void`.
;;  - `subprocess` does not search PATH: use `find-executable-path`.
;;  - A child of your child can hold the pipes open after it exits, so the
;;    timeout must cover reading the output too.
;;
;; Limits:
;;  - The process group is killed only while the direct child is still running.
;;    If it has exited, its background children survive.
;;  - A program that cannot be executed gives status 1 and a message on stderr,
;;    not an exception.
;;  - Output is decoded as UTF-8 (bad bytes are replaced), so copy bytes instead
;;    for binary data.  Output is kept in memory without a size limit.

(require racket/port)

(provide (struct-out result) run)

;; status is #f when the run timed out; stdout and stderr are then partial.
(struct result (status stdout stderr timed-out?) #:transparent)

(define (run program #:timeout [seconds 30] . args)
  (define custodian (make-custodian))
  (define out (open-output-string))
  (define err (open-output-string))
  (dynamic-wind
   void
   (lambda ()
     ;; Shutting the custodian down closes the ports and, with these two
     ;; parameters, kills a still-running child and its process group.
     (parameterize ([current-custodian custodian]
                    [current-subprocess-custodian-mode 'kill]
                    [subprocess-group-enabled #t])
       (define-values (process child-out child-in child-err)
         (apply subprocess #f #f #f program args))
       (close-output-port child-in) ; no interactive input
       (define readers
         (list (thread (lambda () (copy-port child-out out)))
               (thread (lambda () (copy-port child-err err)))))
       (define deadline (+ (current-inexact-milliseconds) (* 1000 seconds)))
       (define finished?
         (for/and ([event (in-list (cons process readers))])
           (sync/timeout
            (max 0 (/ (- deadline (current-inexact-milliseconds)) 1000))
            event)))
       (result (and finished? (subprocess-status process))
               (get-output-string out)
               (get-output-string err)
               (not finished?))))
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
  (require rackunit)
  ;; The child is Racket itself; the last test also needs `sleep` (Unix).
  (define racket (find-executable-path (find-system-path 'exec-file)))
  (define (child code #:timeout [seconds 30] . args)
    (apply run racket #:timeout seconds "-l" "racket/base" "-e" code args))

  (check-equal? (child "(display 1)") (result 0 "1" "" #f))
  (check-equal? (child "(eprintf \"bad\") (exit 3)") (result 3 "" "bad" #f))
  ;; One argument stays one argument, with no shell expansion.
  (check-equal?
   (result-stdout (child "(write (current-command-line-arguments))" "a b" "$HOME"))
   "#(\"a b\" \"$HOME\")")
  ;; More output than a pipe buffers.
  (check-equal?
   (string-length (result-stdout (child "(display (make-string 1000000 #\\x))")))
   1000000)
  (check-true (result-timed-out? (run racket #:timeout 1 "-e" "(sleep 30)")))
  ;; The child exits at once, but its own child still holds the pipes.
  (define start (current-inexact-milliseconds))
  (define orphan
    (child (string-append
            "(define-values (p o i e)"
            "  (subprocess (current-output-port) #f (current-error-port)"
            "              (find-executable-path \"sleep\") \"4\"))")
           #:timeout 2))
  (check-true (result-timed-out? orphan))
  (check-true (< (- (current-inexact-milliseconds) start) 15000)))
