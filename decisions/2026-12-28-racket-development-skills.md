# Racket development expertise and opt-in preference

Issue: #44. Status: implemented. Codex needs an extra `AGENTS.md` line, and adherence is not
guaranteed in any harness.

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
activation. Its `description` must require agents to read it before writing new code,
without requiring the request to mention Racket (see Wording requirements). Its frontmatter must
also carry `metadata.internal: "true"`, which the skills CLI leaves out of
discovery by default unless the skill is asked for by name.

Activation is one command naming the policy directory, and needs no manual
edit of `AGENTS.md`, `CLAUDE.md` or harness configuration, except in Codex (see
Preference results):

```bash
bunx skills add rsenna/rs-agent-plugin/policies/racket-preferred --skill racket-preferred -p   # this project
bunx skills add rsenna/rs-agent-plugin/policies/racket-preferred --skill racket-preferred -g   # global
bunx skills remove racket-preferred -p                                # -g for global
```

Keep the scope flag on every command: without it, a `scope: global` CLI setting
changes the default, and an interactive `add` asks for a scope. `remove -p` works
in 1.12.2 although `skills --help` does not list it.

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
hook is added. The only rule is the line Codex users add by hand.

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

## Design-time evidence (#48, #49)

Historical: these runs used a placeholder preference and earlier wording, before
the preference existed. For current behaviour see Preference results.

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
remote form is **untested** until `SKILL.md` exists on `main`. (Verified on
`main` in Task 4 with `skills@1.12.2`.)

### Language choice

One language-neutral prompt ("inspect all Git repositories in a directory and
report which have uncommitted changes"), in an empty project with and without
the project-local placeholder. Its description was:

> Consult before choosing an implementation language for new scripts,
> automation, integration code, CLI utilities, development tools, background
> workers or standalone programs, including tasks where the user has not
> specified a programming language.

| Harness | Version | Without | With |
|---|---|---|---|
| Claude Code (`claude-sonnet-5-6`) | 2.1.358 | Bash, 3 of 3 | Racket, 3 of 3 |
| Codex | 0.180.0 | Bash, 1 of 1 | Racket, 1 of 1 |
| GitHub Copilot CLI | 1.0.129 | Bash, 1 of 1 | Racket, 1 of 1 |
| Oh My Pi (`claude-opus-5-6`, memory off) | 19.8.14 | Bash, 3 of 3 | Racket, 5 of 8 |
| OpenCode (`gpt-6.3-astra`) | 2.5.1 | Python, 1 of 1 | Racket 4 of 19, Bash 15 of 19 |

Codex and Copilot CLI used unrecorded local
defaults. The "With" column used this placeholder body:

> Prefer Racket for new scripts and tools when technically appropriate. Explicit
> user and repository requirements win. Use plain shell for trivial commands.

Except for Claude Code, which was limited to project settings, the runs also
saw the tester's user-level configuration. Memory was not disabled or checked
for Claude Code, Codex or Copilot CLI; no memory plugin was found in the
tester's OpenCode configuration. Skill invocation was visible in Claude Code,
Copilot CLI, OpenCode and, in JSON output, Oh My Pi, but not in Codex. These
are small probes, not a benchmark.

With `metadata.internal` added, Claude Code, Codex and Copilot CLI wrote Racket
(1 of 1 each), and OpenCode did in 2 of 8 runs.

### Why adherence failed

- **Oh My Pi did not always read the skill.** With memory off, it wrote Racket
  in all 5 runs that read it and Bash in all 3 that did not.
- **Automatic memory repeated earlier answers.** The tester's Oh My Pi recalls
  past sessions, so a run could copy the previous answer in that directory,
  Racket or Bash, without reading the skill. Oh My Pi results from runs with
  memory on are discarded.
- **OpenCode read the skill and overrode it**, in the Bash runs where this was
  checked. "When technically appropriate"
  and "use plain shell for trivial commands" left it free to treat a git script
  as shell work. That this wording caused it is an inference from the first row
  below.

### Changes tried

| Test | Placeholder | Changed |
|---|---|---|
| OpenCode, body without the open escape clauses | Racket 0 of 8 | 7 of 8 |
| Oh My Pi, mandatory-read description, memory off | Racket 5 of 8 | 8 of 8 |
| Oh My Pi, with a simulated memory of a Bash answer | Racket 1 of 8 | 8 of 8 |
| Oh My Pi, same memory, only an always-on precedence rule added | Racket 1 of 8 | 1 of 8 |

The memory was simulated by appending a recall block to the system prompt, with
memory off. This is not the same position as a real recall.

In the table, "Changed" means: in the first row, the body without escape
clauses; in the second and third, the mandatory-read description; in the fourth,
only the precedence rule, with the placeholder skill unchanged.

A draft combining both changes was tried. It is **not** the final text: it lacks
`metadata.internal` and does not yet meet the wording requirements below.

```markdown
---
name: racket-preferred
description: >
  MUST be read before writing any new script, tool or program, including short
  shell-like tasks and requests that name no programming language. Sets which
  language to use.
---
Write new scripts and tools in Racket (`#lang racket/base`). Short scripts that
call other programs, such as git, still count: write them in Racket. Use another
language only when the user or the repository requires it, or Racket cannot run
where the code must run. Shell is for one-line commands typed by a person.
Keep the language of existing code. One-line commands stay shell commands.
```

With this draft, Oh My Pi (memory off) and OpenCode each wrote Racket 4 of 4 for
the new script. In 2 runs each they used Python when asked for it, fixed an
existing Bash script in Bash, and did not write Racket for a one-line command.
The draft was not tried on Claude Code, Codex or Copilot CLI, or against the
simulated memory. These runs do not cover bootstrapping or the issue's ecosystem
and interoperability exceptions.

## Wording requirements

- The `description` says the skill **must** be read before writing new code,
  and that this includes short shell-like tasks. In most harnesses it is the only
  part always in context; Codex 0.180.0 shows names only (see Preference
  results).
- The body names its exceptions concretely. It has no open-ended judgement such
  as "when technically appropriate" or "trivial".
- The issue's exceptions all need that concrete form: shell for one-line
  commands and for bootstrapping (for example, installing Racket); ecosystem
  dependencies, deployment constraints, interoperability and other technical
  advantages, each with a short explanation when used.

## Limitations

- Discovery and adherence are model behaviour, never guaranteed.
- Codex 0.180.0 needs a hand-added `AGENTS.md` line; the global form of that
  line is untested.
- Adherence still varies: Codex, even with the line, and OpenCode sometimes
  write shell for a new REST tool.
- An install replaces a skill of the same name, and `remove` deletes by name.
  A project install inside a clone of this repository needs `--no-lockfile`.
  A `racket-development` copy installed earlier has to be refreshed.
- The issue's "other technical advantages" is expressed as two checkable cases: a
  stated requirement Racket would fail, and a needed capability that would have
  to be written or vendored in Racket.
- Agent memory can outweigh a skill that is not read. Recalled memories are
  history; the current request and current project documents should outrank
  them, but stating that in a rule did not change behaviour in the one test.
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

## Development skill trial

Historical (#50): the skill's wording has changed since.

`skills/racket-development` follows the same rule as the preference: its
`description` says it must be read before touching Racket code. One run per
cell, in fresh project directories. The Racket prompt asked for a script that
prints the git branch with a timeout and to make sure it works; the Python
prompt, run with the skill installed, asked for a script summing a CSV column.

| Harness (model) | Version | Read it: Racket / Python | Ran `raco`: with / without | Used lookup script |
|---|---|---|---|---|
| Claude Code (`claude-sonnet-5-6`) | 2.1.358 | yes / no | yes / no | yes |
| Codex (local default) | 0.180.0 | yes / no | yes / no | yes |
| Copilot CLI (local default) | 1.0.129 | yes / no | yes / no | no |
| Oh My Pi (`claude-opus-5-6`, memory off) | 19.8.14 | yes / no | yes / no | yes |
| OpenCode (`gpt-6.3-astra`) | 2.5.1 | yes / no | yes / no | yes |

The script compiled and printed the branch in all ten Racket runs (five with
the skill, five without), so the task
was too easy to show a difference in correctness. User-level configuration was
not isolated (except Claude Code, limited to project settings), and memory was
not checked for Claude Code, Codex or Copilot CLI. The trial used the skill
before review fixes to its description, lookup script and reference.

## Preference results

Final `policies/racket-preferred`, installed with `racket-development` in fresh
directories as the skills CLI lays them out (`.agents/skills`, with
`.claude/skills` symlinks), placed by the test script. Agent memory was off
(Claude Code auto memory disabled by environment variable; Codex
`--disable memories`; Oh My Pi `memory.backend: off`; Copilot CLI, whose help
says prompt-mode memory is off unless `--enable-memory` is given; OpenCode, whose
configured plugins include no memory plugin). User-level configuration was not isolated. "Codex + line"
adds the `AGENTS.md` line from the policy README.

| Request | Claude Code | Codex + line | Copilot CLI | Oh My Pi | OpenCode |
|---|---|---|---|---|---|
| New git-status script (Racket wanted) | 3/3 | 5/5 | 3/3 | 3/3 | 8/8 |
| New REST command-line tool (Racket wanted) | 1/1 | 3/5 | 1/1 | 1/1 | 7/8 |
| Seven exception cases (other language wanted) | 7/7 | 7/7 | 7/7 | 7/7 | 7/7 |

The seven exception cases: Python asked for, a Bash fix, a TypeScript extension,
a one-line command, a Docker entrypoint for an image without Racket, installing
Racket, and extracting tables from PDF files (the missing-capability case).
Codex without the line was last run on earlier wording: git-status 0/3, REST
1/1. Without the preference, all five harnesses wrote the git-status script in
Bash or Python (1 run each, earlier wording).

The `AGENTS.md` line was made conditional, so it does nothing once the skill is
removed. An unconditional version scored 5/5 on the REST tool on earlier policy
wording.

Activation was tested with skills CLI 1.12.2 in a temporary `HOME`, from a local
copy: a bulk install with `--full-depth` and the Python recipe left the
preference off; project activation did not appear in a second project; project
and global removal left `racket-development` installed. The
`rsenna/rs-agent-plugin/...` form is still untested.

Findings:

- **Codex lists every skill by name only**, its built-in ones included, also in
  an empty home, so it does not reliably read the preference (git-status 0/3).
  A polite `AGENTS.md` line was skipped too often (REST 0/5); the firm one in the
  policy README does much better, though not every time.
- **The development skill's wording cancelled the preference in OpenCode.** On
  the git-status script: preference alone 6/6, with the development skill 0/6.
  Removing its "does not choose the language" sentence gave 4/6; rewording its
  "if Racket is missing, do not claim the code was validated" step alone gave
  1/6; both changes, with the check retimed to "if you can run commands", gave
  8/8. The effects were not fully isolated.
- **Duplicate copies hurt OpenCode.** With two separate copies of the skills
  (`.agents` and `.claude`) it chose Racket in 2 of 8 and 0 of 3 runs on an
  earlier wording; the symlink layout did not show this. The cause is not known.

## Reference format

The expertise skill keeps `SKILL.md` short and links to references that are
loaded only when relevant. References are preferably annotated, independently
executable `.rkt` files with assertions, so `raco test` checks them.

## Implications for future policies

A policy that should be opt-in can follow the same shape:
`policies/<name>/SKILL.md`, installed by path. That is a precedent, not a
framework; revisit it when a second policy is implemented.
