# Racket references

| File | Read it when |
|---|---|
| [subprocess.rkt](subprocess.rkt) | running another program: arguments, output, exit code, timeout |

## Writing a reference

Each reference is one annotated `.rkt` file that an agent can read on its own.

- Declare `#lang` and every `require`.
- Show short, idiomatic examples with their expected results.
- Assert those results in `(module+ test ...)`.
- Explain common mistakes and differences from familiar languages.
- State version or platform constraints.
- Use no network, private paths or machine-specific state; be safe to rerun.
- Write original code. Third-party code needs a licence that clearly permits
  redistribution with this plugin, recorded with attribution; if that is unknown
  or unclear, leave the code out.
- Pass `raco make` and `raco test`, then add a row to the table above.
