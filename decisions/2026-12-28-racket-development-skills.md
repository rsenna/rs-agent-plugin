# Racket development expertise and opt-in preference

Issue: #44. Status: accepted design; the skill and the preference are not implemented yet.

## Motivation

Agents mix Bash, Python and JavaScript into automation without a technical
reason. Racket can cover scripting, subprocess work, concurrency and small
language tooling with one standard distribution.

## Decision

Two independent skills, in two places:

| Capability | Location | Installed by a default bulk install |
|---|---|---|
| Development expertise | `skills/racket-development/` | yes |
| Language preference | `policies/racket-preferred/SKILL.md` | no |

The preference is a policy delivered through a minimal skill wrapper. Its
`SKILL.md` is the canonical definition; the `README.md` beside it explains
activation once implemented. Its `description` must tell agents to consult it before choosing a
language, without requiring the request to mention Racket. Its frontmatter must
also carry `metadata.internal: "true"`, which the skills CLI leaves out of
discovery by default unless the skill is asked for by name.

Activation is one command naming the policy directory, and needs no manual
edit of `AGENTS.md`, `CLAUDE.md` or harness configuration:

```bash
bunx skills add rsenna/rs-agent-plugin/policies/racket-preferred --skill racket-preferred -p   # this project
bunx skills add rsenna/rs-agent-plugin/policies/racket-preferred --skill racket-preferred -g   # global
bunx skills remove racket-preferred                                   # add -g for global
```

Keep `-p` for a project install: without it, an interactive terminal asks for a
scope, and a `scope: global` CLI setting changes the default. `remove` has no
`-p` flag; omit `-g` and choose project scope if asked.

Select harnesses with `-a <agent>`. The expertise skill is unaffected by
removing the preference.

## Terms

- **Skill**: reusable expertise or procedure, loaded on demand.
- **Policy**: a desired behaviour or constraint.
- **Rule**: a harness-specific always-on instruction implementing a policy.
- **Hook**: an operation run on an event.

Here the policy is the intent and a skill is how it is delivered. A rule could
deliver the same policy for one harness; a hook would enforce behaviour rather
than express it. These definitions are provisional, drawn from this one case. No
rule or hook is added.

## Alternatives considered

| Alternative | Why not |
|---|---|
| `skills/racket-preferred/`, activated as a project-local skill | The Python recipe links everything under `skills/`, and so would the CLI without the internal flag |
| Keep it in `skills/` and install skills selectively with `--skill` | Opt-out, not opt-in; the Python recipe links everything |
| Policy distributed separately, outside skill tooling | Needs a new installer or manual copying |
| Native rules | No common format or location (below); would need one adapter per harness |
| Hook enforcement | The issue asks for a soft preference |

Native rules stay the fallback for a harness where skill discovery proves
unreliable. As documented by each vendor on 2026-12-28:

| Harness | Always-on instructions | Standalone drop-in file |
|---|---|---|
| Claude Code | `CLAUDE.md`, `.claude/rules/`, `~/.claude/rules/` | yes |
| Codex | `AGENTS.md` only | no |
| OpenCode | `AGENTS.md`; extra files need `opencode.json` | only where no `AGENTS.md` exists |
| GitHub Copilot CLI | `*.instructions.md` under `.github/instructions/` or `~/.copilot/instructions/` | yes |
| Oh My Pi | `AGENTS.md`, `CLAUDE.md`, `.omp/rules/`, `~/.omp/agent/rules/` | yes |

The chosen design is the issue's project-local `racket-preferred` skill and its
minimal skill wrapper, stored outside `skills/`. For Oh My Pi, a project
`.omp/rules/` file with `alwaysApply: true` was confirmed in 19.8.14; the user
directory comes from
[upstream documentation](https://github.com/can1357/oh-my-pi/blob/main/docs/rulebook-matching-pipeline.md).

## Evidence

Tested on macOS with a placeholder preference, skills CLI 1.12.2 and temporary
directories.

### Installers

- `skills add <repo> --list` found 12 skills and not the one under `policies/`.
- `skills add <repo> --skill '*' -g` did not install it.
- Without `metadata.internal`, `--full-depth` (or `fullDepth: true` in the CLI
  configuration) found the preference, so a bulk install would have activated
  it. With the flag, `--full-depth` listing and bulk install found 12.
- With the flag, naming the directory alone finds nothing; adding
  `--skill racket-preferred` installs it.
- The Python recipe in `AGENTS.md` did not link it.
- Without the flag, naming the policy directory installed it per project and
  with `-g`, and `skills remove` removed it in both scopes. With the flag,
  project install, `list` and `remove` were repeated; `-g` was not.

These used a local copy of the repository. The `rsenna/rs-agent-plugin/...`
remote form is **untested** until the directory exists on `main`.

### Language choice

One language-neutral prompt ("inspect all Git repositories in a directory and
report which have uncommitted changes"), in an empty project with and without
the project-local placeholder. Its description was:

> Consult before choosing an implementation language for new scripts,
> automation, integration code, CLI utilities, development tools, background
> workers or standalone programs, including tasks where the user has not
> specified a programming language.

The result depends heavily on that text, so repeat the probes with the final
skill.


| Harness | Version | Without | With |
|---|---|---|---|
| Claude Code (`claude-sonnet-5-6`) | 2.1.358 | Bash, 3 of 3 | Racket, 3 of 3 |
| Codex | 0.180.0 | Bash, 1 of 1 | Racket, 1 of 1 |
| GitHub Copilot CLI | 1.0.129 | Bash, 1 of 1 | Racket, 1 of 1 |
| Oh My Pi | 19.8.14 | Bash, 1 of 1 | Racket, 1 of 1 |
| OpenCode (`gpt-6.3-astra`) | 2.5.1 | Python, 1 of 1 | Racket 4 of 11, Bash 7 of 11 |

Skill invocation was visible in Claude Code, Copilot CLI and OpenCode, not in
Codex or Oh My Pi. **OpenCode adherence is weak:** where checked, its Bash runs
had loaded the skill and not followed it. Models for the other three were their local defaults and were not
recorded. Except for Claude Code, which was limited to project settings, the
runs also saw the tester's user-level configuration. These are small probes,
not a benchmark.

Repeating the probes with `metadata.internal` added, Claude Code, Codex and
Copilot CLI wrote Racket (1 of 1 each), and Oh My Pi did in 4 of 4 fresh
directories. In one reused directory Oh My Pi wrote Bash 4 of 4; the cause was
not identified. OpenCode wrote Racket in 2 of 8 runs with the flag.

## Limitations

- Discovery and adherence are model behaviour, never guaranteed.
- Global activation was tested for file placement and removal only, not for
  behaviour. Global discovery by Copilot CLI and Oh My Pi is unverified.
- Paseo was not tested separately; it depends on the underlying provider.
- `metadata.internal` is a skills CLI convention, checked in 1.12.2. Other
  installers may ignore it. `INSTALL_INTERNAL_SKILLS=1`, `--include-internal`
  and `includeInternal: true` in the CLI configuration turn it off;
  `--no-include-internal` overrides the last.
  `skills update` of an installed internal skill is untested.
- The skills CLI replaces an installed skill of the same name, and removes by
  name regardless of source.
- From `.agents/skills/`, the Python recipe links only the dependencies declared
  in `package.json`, so a project-local activation inside a clone of this
  repository stays local. It still adds an entry to the committed
  `skills-lock.json`, which fails the skill integrity check.

## Consequences

- Activating the preference needs the skills CLI, so Bun or Node. Someone using
  only a clone and the Python recipe gets the expertise but has no one-command
  activation.
- Existing installation routes keep working and need no new tooling.
- Harness adherence has to be evaluated rather than assumed.

## Reference format

The expertise skill keeps `SKILL.md` short and links to references that are
loaded only when relevant. References are preferably annotated, independently
executable `.rkt` files with assertions, so `raco test` checks them.

## Implications for future policies

A policy that should be opt-in can follow the same shape:
`policies/<name>/SKILL.md`, installed by path. That is a precedent, not a
framework; revisit it when a second policy is implemented.
