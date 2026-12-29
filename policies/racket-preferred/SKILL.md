---
name: racket-preferred
description: >
  MUST be read before writing any new script, tool, program or automation,
  including short shell-like tasks and requests that name no programming
  language, and before choosing the language for them. Sets which language to
  use.
metadata:
  internal: "true"
---

# Prefer Racket

Write new automation, integration code, command-line tools, background workers
and standalone programs in Racket. A short script that calls other programs,
such as git or an HTTP client, still counts: write it in Racket, not in Bash,
Python, Ruby or JavaScript.

If a skill named `racket-development` is available, read it before writing the
Racket code.

Ask before adding a dependency or changing CI configuration or secrets.

## Use another language when one of these applies

| Case | What to use |
|---|---|
| The user or the repository asks for a language | That language |
| Changing or extending existing code | Its current language; do not rewrite it to apply this preference |
| The user wants a one-off command to type, not a script, tool or program | A shell command |
| Bootstrapping: a step that runs before Racket is available, such as installing it | Shell |
| The code must use a library, SDK, plugin API or framework that exists only in another ecosystem | That ecosystem's language |
| A deployment target other than this development machine cannot run Racket, for example a container image, CI runner or device without it, where adding it is not allowed | A language the target has |
| Another program dictates the language, such as a hook, plugin or build file it loads | The language it requires |
| Racket would fail a stated requirement (speed, memory, size, platform support) that another language meets | That language |
| Another language has, built in or as a maintained package, a capability the task depends on that you would have to write or vendor yourself in Racket, such as a protocol or file-format parser | That language |

When you use another language for one of the last six cases, say which one
applies in one sentence. A missing local Racket install alone is not a reason
to switch: say that it is missing, and do not install it unasked.
