# racket-preferred

Opt-in preference for choosing Racket for new scripts and tools. The policy is
[`SKILL.md`](SKILL.md). It lives outside `skills/` so a bulk install does not
activate it.

```bash
# this project
bunx skills add rsenna/rs-agent-plugin/policies/racket-preferred --skill racket-preferred -p
# every project
bunx skills add rsenna/rs-agent-plugin/policies/racket-preferred --skill racket-preferred -g
# remove (add -g for a global install)
bunx skills remove racket-preferred
```

**Codex needs one more step.** Codex 0.180.0 shows the model skill names
without their descriptions, so the skill is not reliably read on its own. Add
this line to the project's `AGENTS.md`, and delete it when you remove the
preference:

```markdown
You MUST open the `racket-preferred` skill file and follow it before writing any new script, tool or program, even when asked to reply with code only.
```

For a global activation the line would go in `~/.codex/AGENTS.md`; that has not
been tested.

The commands above use the GitHub path, which is untested until this directory
is on `main`; the tests used a local copy.

Removing it leaves the `racket-development` skill in place. It is a soft
preference: harnesses do not follow it every time. See
[the design decision](../../decisions/2026-12-28-racket-development-skills.md)
for limitations.
