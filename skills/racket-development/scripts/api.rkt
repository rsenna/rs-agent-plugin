#!/usr/bin/env racket
#lang racket/base

;; Look up what a module exports, and one identifier's arity, keywords and doc
;; page, without a browser.  Usage: api.rkt <module-path> [identifier]
;; It loads the module, which runs that module's code: use it on installed
;; libraries only.  Source files are not accepted.
;; Needs a full Racket distribution (scribble-lib and racket-index).

(require scribble/xref
         setup/xref)

;; A collection path such as "racket/string"; #f for anything else, so that no
;; source file is ever loaded.
(define (module-path-of text)
  (define mod (string->symbol text))
  (and (module-path? mod) mod))

;; All run-time (phase 0) exports.  Both lists matter: procedures with keyword
;; arguments, such as `string-split`, are exported as syntax.
(define (exports mod)
  (dynamic-require mod (void))
  (define-values (variables syntaxes) (module->exports mod))
  (define (names table)
    (cond [(assv 0 table) => (lambda (row) (map car (cdr row)))]
          [else '()]))
  (sort (append (names variables) (names syntaxes)) symbol<?))

;; 2, "at least 1", or a list of those.
(define (arity->string arity)
  (cond [(arity-at-least? arity)
         (format "at least ~a" (arity-at-least-value arity))]
        [(list? arity) (format "~a" (map arity->string arity))]
        [else (format "~a" arity)]))

;; A description of one export, or #f if the module does not export it.
(define (describe mod id)
  (and (memq id (exports mod))
       ;; A macro or core form has no run-time value: requiring it raises.
       (let ([value (with-handlers ([exn:fail:syntax? (lambda (_) #f)])
                      (dynamic-require mod id (lambda () #f)))])
         (if (procedure? value)
             (let-values ([(required accepted) (procedure-keywords value)])
               (format "arity: ~a\nrequired keywords: ~a\naccepted keywords: ~a"
                       (arity->string (procedure-arity value)) required accepted))
             "not a procedure (syntax or a constant): read the doc page"))))

(define (doc-page mod id)
  (define xref (load-collections-xref))
  (define tag (xref-binding->definition-tag xref (list mod id) 0))
  (cond [tag (define-values (path anchor) (xref-tag->path+anchor xref tag))
             (if anchor (format "~a#~a" path anchor) (format "~a" path))]
        [else "none found"]))

(module+ main
  (require racket/cmdline)
  (command-line
   #:args (module-path [identifier #f])
   (define mod (module-path-of module-path))
   (unless mod
     (eprintf "not a library module path: ~a\n" module-path)
     (exit 1))
   (with-handlers ([exn:fail:filesystem:missing-module?
                    (lambda (_)
                      (eprintf "no such module: ~a\n" module-path)
                      (exit 1))])
     (dynamic-require mod (void)))
   (cond
     [(not identifier) (for ([name (exports mod)]) (displayln name))]
     [else
      (define id (string->symbol identifier))
      (define description (describe mod id))
      (unless description
        (eprintf "~a does not export ~a\n" mod id)
        (exit 1))
      (printf "~a\ndoc: ~a\n" description (doc-page mod id))])))

(module+ test
  (require rackunit)
  (check-not-false (memq 'string-split (exports 'racket/string)))
  (check-not-false (memq 'string-prefix? (exports 'racket/string)))
  (check-regexp-match #rx"#:trim\\?" (describe 'racket/string 'string-split))
  (check-false (describe 'racket/string 'string-starts-with?))
  ;; Macros and core forms are described, not crashed on.
  (for ([form '(define for/list)])
    (check-regexp-match #rx"not a procedure" (describe 'racket/base form)))
  (check-false (module-path-of "dir/file.rkt"))
  (check-equal? (arity->string (procedure-arity list)) "at least 0"))
