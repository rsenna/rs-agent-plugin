# rs-agent-plugin

_Personal AI agent plugin: a collection of agent-agnostic skills_.

- GitHub issue → PR workflow, factored into separate skills.
- Obsidian
- Graphify usage
- etc.

## Install

Download the repo (or add it as a git submodule) and wire the skills into your agent runtime:

```bash
git clone https://github.com/rsenna/rs-agent-plugin.git
cd rs-agent-plugin
# install under $HOME/.agents/skills by default
python3 - <<'PY'
import os, pathlib
root = pathlib.Path.cwd()
default_root = pathlib.Path.home() / ".agents" / "skills"
install_root = pathlib.Path(os.environ.get("AGENT_SKILLS_ROOT") or default_root)
install_root.mkdir(parents=True, exist_ok=True)
# this repo's skills, plus any upstream ones synced per "Shared skill dependencies"
sources = [root / "skills", root / ".agents" / "skills"]
for skill_md in (md for src in sources for md in sorted(src.glob("*/SKILL.md"))):
    skill_dir = skill_md.parent
    target = install_root / skill_dir.name
    if target.exists() or target.is_symlink():
        print(f"Skipping existing skill: {target}")
        continue
    target.symlink_to(skill_dir)
PY
```

Override `AGENT_SKILLS_ROOT` if your agent looks elsewhere. This recipe
never replaces existing skills; inspect any skipped path before changing it. The scan includes
`hindsight-homelab`. Restart the agent to refresh its skill catalog.

### Alternate install: vercel-labs/skills

This repo is also installable via [vercel-labs/skills](https://github.com/vercel-labs/skills)
(`bunx skills`, or `npx skills` if you don't have Bun), which discovers skills
the same way (`skills/<name>/SKILL.md` with `name`/`description` frontmatter)
and installs across dozens of agents:

```bash
bunx skills add rsenna/rs-agent-plugin --skill '*' -a claude-code -a opencode -g
```

**This replaces any installed skill of the same name**, without prompting when
it detects that an agent is running it. Check `bunx skills list -g` first, or use
the Python recipe above, which never overwrites. (Avoid `--all`: it targets every
supported agent, whatever `-a` says.)

A global install (`-g`) lands the "universal" copy at `~/.agents/skills/<name>/`
and symlinks it into each other target agent's own skills folder (e.g.
`~/.claude/skills/<name>` → `~/.agents/skills/<name>`) — no duplication, and the
`~/.agents/skills` root matches the python recipe above's own default. Note
`<name>` there is each `SKILL.md`'s **frontmatter** `name:`, not its directory
name — identical to the directory name, except that `clawhub.obsidian-cli` and
`clawhub.obsidian-bases` install under `obsidian-official-cli` and
`obsidian-bases` respectively via `bunx`/`npx skills` (their frontmatter
names), vs. their directory names via the python recipe above. Either way
works standalone; installing the *same* skill through both methods just gets
you two separately-named copies for those two, not a conflict. A project-local
install (no `-g`) roots the same layout at `./.agents/skills/` instead. Either
way, every `SKILL.md` in this plugin resolves its own plumbing scripts relative to
wherever it was actually installed, so both install paths work.

### Shared skill dependencies

The issue and PR workflows also depend on upstream skills listed in
`package.json`. Install [mise](https://mise.jdx.dev/), then run:

```bash
mise install node uv
mise exec -- npm ci --ignore-scripts
mise exec -- uv sync --locked
mise exec -- ./node_modules/.bin/skills sync --frozen-lockfile -y
```

The last command installs the pinned upstream skills into this project's agent
directories; select agents with `-a <agent>` if auto-detection is not suitable.
To use them across projects, run it in the clone you keep (links into a
temporary worktree break when it is removed), then rerun the Python recipe
above: it also links the skills synced into `.agents/skills/`, and still skips
anything already installed. For an agent with its own skills folder, rerun it
with that root too, e.g. `AGENT_SKILLS_ROOT="$HOME/.claude/skills"`.

Avoid `skills add ... -g` for these: it replaces an existing skill of the same
name, without prompting when it detects that an agent is running it.

These are upstream-maintained skills; review their contents and security
assessments before use. `context-engineering` is included because
`spec-driven-development` references it. To update, change the revisions in
`package.json`, then refresh `skills-lock.json` with
`mise exec -- ./node_modules/.bin/skills sync -y`.
Don't edit synced skills in place, including through global links: updates
replace them. An agent may need a restart before newly installed skills appear.

## PR-related Skills

- **`map-issue-to-tasks`**:
  1. Analyse a GitHub issue.
  2. Enrich it against a template.
  3. Break it into a dependency-ordered task list (`tasks/issue-<n>-<slug>.md`).
- **`fix-mapped-issue`**:
  1. Implement the mapped tasks.
  2. Ship each through `pull-request-process`.
  3. Close the issue once everything is merged.
- **`pull-request-process`** — the safe way to ship a change:
  1. Create a feature branch in its own worktree.
  2. Run the project's quality gate.
  3. Push the branch to `origin`.
  4. Open a PR.
  5. Stop and wait for review.
  6. Fix each review thread through the same flow.

The `pull-request-process` skill is called by the other two skills, as a building block.

Each skill's `SKILL.md` documents its own commands and guardrails in full.

## Guardrails these skills share

- **ALWAYS use a _PR_ to send code changes**.
- **NEVER touch the `main`/`master` _branch_**.
- **NEVER _merge_ a PR or mark it ready**.
  - Instead, bots/maintainer will review and merge.
- **NEVER _resolve_ review threads**.
  - Reply, and let the maintainer resolve.
- **NEVER _push_, UNLESS the project's own quality gate is green**.
  - Make an explicit-refspec push to a feature branch instead.

## Development Remarks

### Graphify

#### Summary

This repo uses Graphify to build a queryable knowledge graph of its own codebase: god nodes, community structure, cross-file relationships. The `graphifyy` package and its dependencies are locked in `uv.lock`.

After code changes, run `mise exec -- uv run --locked graphify update .` to keep the committed graph current before it ships into a PR.

#### Queries

For codebase questions, run `mise exec -- uv run --locked graphify query "<question>"` before falling back to raw grep or file browsing (see `AGENTS.md`).

`mise exec -- uv run --locked graphify path "<A>" "<B>"` and `mise exec -- uv run --locked graphify explain "<concept>"` work the same way for narrower lookups.

#### Files

`graphify-out/graph.json` and `graphify-out/GRAPH_REPORT.md` are committed: the graph and its audit report are real outputs worth having on a fresh clone and worth tracking in history.

Everything else under `graphify-out/` (`graph.html`, `manifest.json`, `cost.json`, `cache/`, `.graphify_*`) is local bookkeeping and stays gitignored. Those artifacts can be regenerated, but semantic extraction from a fresh clone can redo non-trivial LLM work/cost.

#### Merge conflicts on `graph.json`/`GRAPH_REPORT.md`

Both files are generated, so a textual 3-way merge between branches that each regenerated the graph conflicts even when nothing about its meaning diverged. `.gitattributes` routes them through a custom merge driver that regenerates instead of diffing — see `AGENTS.md` for the one-time per-clone setup command, and [the design doc](decisions/2026-10-26-graphify-merge-driver-design.md) for the full rationale.

## Private configuration

Set `PR_BOT_DOPPLER_PROJECT` and `PR_BOT_DOPPLER_CONFIG` in the
operator environment before using the issue or pull request helpers.
They no longer select a deployment by default.

For `repo-standard scaffold`, set `REPO_STANDARD_SPECIFY_REF` to a trusted
`.specify` template when the target needs Spec Kit files. The template must
include `memory/constitution.md`. Audits do not need a template.

For shared memory, configure `HINDSIGHT_PROFILE`, `HINDSIGHT_URL`
and `HINDSIGHT_BANK` privately. See the [skill](skills/hindsight-homelab/SKILL.md)
for destination checks. Do not commit machine-specific settings.

## Design decisions

[Decision records](decisions/) explain why the project adopted a design.
Follow current skill instructions for operational steps. Before publishing,
review generated graph output as well as documentation for private details.
