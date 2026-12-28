# racket-preferred

Opt-in preference for choosing Racket for new scripts and tools. The policy is
[`SKILL.md`](SKILL.md). It lives outside `skills/` so a bulk install does not
activate it.

Every command below names its scope, `-p` (this project) or `-g` (global),
because a CLI configured with `scope: global` otherwise defaults to global.

Before installing, run `bunx skills list -p` (or `-g`). The CLI
replaces a skill already named `racket-preferred`, whatever its source, and
`remove` deletes by name.

```bash
# this project
bunx skills add rsenna/rs-agent-plugin/policies/racket-preferred --skill racket-preferred -p
# every project
bunx skills add rsenna/rs-agent-plugin/policies/racket-preferred --skill racket-preferred -g
# remove from this project
bunx skills remove racket-preferred -p
# remove a global install
bunx skills remove racket-preferred -g
```

**Codex needs one more step.** Codex 0.180.0 shows the model skill names
without their descriptions, so the skill is not reliably read on its own. Add
this line to the project's `AGENTS.md`, and delete it when you remove the
preference (if you forget, it does nothing once the skill is gone):

```markdown
If a `racket-preferred` skill is installed, you MUST open its file and follow it before writing any new script, tool or program, even when asked to reply with code only. Otherwise ignore this line.
```

For a global activation the line would go in `~/.codex/AGENTS.md`; that has not
been tested.

The commands above use the GitHub path, which is untested until this directory
is on `main`; the tests used a local copy.

**Update `racket-development` too.** A copy installed before this preference
existed has wording that makes OpenCode ignore it. Refresh it with
`bunx skills add rsenna/rs-agent-plugin --skill racket-development -p` (use
`-g` instead of `-p` for a global copy). A copy linked by the Python recipe updates with `git pull`.

**Inside a clone of this repository,** add `--no-lockfile`, so the install does
not change the committed `skills-lock.json` and fail the integrity check.

Removing it leaves the `racket-development` skill in place. It is a soft
preference: harnesses do not follow it every time. See
[the design decision](../../decisions/2026-12-28-racket-development-skills.md)
for limitations.
