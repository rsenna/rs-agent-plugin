---
name: racket-development
description: >
  MUST be read before writing, changing, reviewing, debugging or testing any
  Racket code (.rkt files and #lang racket scripts), including short scripts and
  one-off automation, command-line utilities, libraries and language tools
  written in Racket. Gives the idioms, the way to check APIs from a terminal, and
  the commands that validate the result.
---

# Racket development

`<skill>` below is the directory holding this file. Replace it with that full
path: commands run from the project, not from the skill.

## Before writing Racket

1. Check `racket --version` and `raco help` if you can run commands. If Racket
   is missing on this machine, still write the code in Racket, say it is unvalidated, and do not
   install anything unasked.
2. Follow the project's existing `#lang`, layout and conventions.
3. Use only APIs that the installed version has.
4. Check every identifier and signature you are not certain of (next section).

## Check APIs from a terminal

Do not rely on memory or on other Lisps and Schemes. `raco docs` opens a
browser, so use this script. It needs a full Racket distribution, not Minimal
Racket; if it cannot run, say that the lookup was unavailable.

```bash
racket "<skill>/scripts/api.rkt" racket/string               # everything it exports
racket "<skill>/scripts/api.rkt" racket/string string-split  # arity, keywords, doc page
```

The script loads the module, which runs its code, so use it on installed
libraries only; read a project's source instead. The doc page it prints is a local HTML file; read it for behaviour and
contracts. Before depending on a package outside the standard distribution,
check `raco pkg show <name>` (installed) and `raco pkg catalog-show <name>`
(available; needs the network), and ask before adding one.

## Idioms

- Reusable modules: `#lang racket/base` with explicit `require`s. `#lang racket`
  is acceptable for a standalone script.
- Use the standard library; add no dependency or abstraction without a need.
- Write ordinary functions before macros.
- A module prints every non-void top-level value, `(module+ main ...)` included.
  Wrap calls such as `write-string` or `hash-ref!` used only for effect in `void`.
- Do not transliterate another language: prefer `for/list`, `for/fold`, `match`,
  immutable hashes and `define` over mutation and manual loops.
- Keep reusable logic at module level and the entry point in `(module+ main ...)`,
  with `racket/cmdline` for arguments.

## Automation and integration

- Run programs directly with `system*` or `subprocess` and one string per
  argument. Do not build a shell command string.
- Use paths (`build-path`), not string concatenation.
- Handle exit code, stdout and stderr explicitly, drain both pipes while the
  process runs, set a timeout and clean up. Bound what you capture.
  See `<skill>/references/subprocess.rkt`.
- Run without prompting; offer structured output (`json`) when a program will
  read the result.
- Make repeated runs safe.
- Never embed credentials or private deployment details.

## Validate before reporting success

```bash
raco make path/to/file.rkt      # compiles
raco test path/to/file.rkt      # runs (module+ test ...) with rackunit
racket path/to/file.rkt ...     # the entry point, including a failure case
```

Put tests in `(module+ test ...)` using `rackunit`. `raco test` on a module
without a `test` submodule just runs its top level, side effects included, and
proves little. Report which commands you ran and what
they printed; if you could not run them, say the code is unverified.

## References

Load only what the task needs. `<skill>/references/README.md` lists them.
