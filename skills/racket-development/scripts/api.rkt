#!/usr/bin/env racket
#lang racket/base

;; Look up what a module exports, and one identifier's arity, keywords and doc
;; page, without a browser.  Usage: api.rkt <module-path> [identifier]

(require scribble/xref
         setup/xref)

;; All run-time (phase 0) exports.  Both lists matter: procedures with keyword
;; arguments, such as `string-split`, are exported as syntax.
(define (exports mod)
  (dynamic-require mod (void))
  (define-values (variables syntaxes) (module->exports mod))
  (define (names table)
    (cond [(assv 0 table) => (lambda (row) (map car (cdr row)))]
          [else '()]))
  (sort (append (names variables) (names syntaxes)) symbol<?))

;; A description of one export, or #f if the module does not export it.
(define (describe mod id)
  (and (memq id (exports mod))
       (let ([value (dynamic-require mod id (lambda () #f))])
         (if (procedure? value)
             (let-values ([(required accepted) (procedure-keywords value)])
               (format "arity: ~a\nrequired keywords: ~a\naccepted keywords: ~a"
                       (procedure-arity value) required accepted))
             "not a procedure (syntax or a constant): read the doc page"))))

(define (doc-page mod id)
  (define xref (load-collections-xref))
  (define tag (xref-binding->definition-tag xref (list mod id) 0))
  (cond [tag (define-values (path anchor) (xref-tag->path+anchor xref tag))
             (format "~a#~a" path anchor)]
        [else "none found"]))

(module+ main
  (require racket/cmdline)
  (command-line
   #:args (module-path [identifier #f])
   (define mod (string->symbol module-path))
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
  (check-false (describe 'racket/string 'string-starts-with?)))
