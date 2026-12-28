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
without their descriptions, so the skill is not read by itself. Add this line to
the project's `AGENTS.md` (or `~/.codex/AGENTS.md` for a global activation), and
delete it when you remove the preference:

```markdown
Before writing any new script or program, read the `racket-preferred` skill and follow it.
```

Removing it leaves the `racket-development` skill in place. It is a soft
preference: harnesses do not follow it every time. See
[the design decision](../../decisions/2026-12-28-racket-development-skills.md)
for limitations.
