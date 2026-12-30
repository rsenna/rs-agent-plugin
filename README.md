# rs-agent-plugin

_Personal AI agent plugin: a collection of agent-agnostic skills_.

- GitHub issue → PR workflow, factored into separate skills.
- Obsidian
- Graphify usage
- etc.

## Install

Download the repository or add it as a submodule, then follow the
[installation instructions](AGENTS.md#installation) for the bundled and
upstream skills. The alternate installer **replaces existing skills with the
same name**; inspect installed skills before using it.

## Racket support

Racket support is split into two independent capabilities:

- **`racket-development`** ([`skills/racket-development/`](skills/racket-development/)):
  Racket development expertise and validation guidance. Included in bulk installs
  (`--skill '*'` or the clone recipe in [AGENTS.md](AGENTS.md#installation)).
- **`racket-preferred`** ([`policies/racket-preferred/`](policies/racket-preferred/README.md)):
  opt-in preference to choose Racket for new scripts and tools. Excluded from
  bulk installs.

Every `skills` command below uses the pinned `skills@1.12.2` CLI (or
`./node_modules/.bin/skills` after `npm ci`) and passes `-p` (this project)
or `-g` (global) explicitly so a CLI `scope: global` setting does not change
the target. Check `bunx skills@1.12.2 list -p` (or `-g`) before installing
because `add` replaces an existing skill of the same name and `remove` deletes
by name. The `add` commands include `--no-lockfile` so running them inside a
clone of this repository does not modify `skills-lock.json`. Outside a clone of
this repository, omit `--no-lockfile` so `skills` records new installs and
updates any existing `skills-lock.json` source entry rather than leaving it
stale or untracked.
(`npx skills@1.12.2` works wherever `bunx skills@1.12.2` is shown.)

**Expertise only (`racket-development`):**

```bash
# this project
bunx skills@1.12.2 add rsenna/rs-agent-plugin --skill racket-development -p --no-lockfile
# every project
bunx skills@1.12.2 add rsenna/rs-agent-plugin --skill racket-development -g --no-lockfile
```

**Preference only (`racket-preferred`):**

```bash
# this project
bunx skills@1.12.2 add rsenna/rs-agent-plugin/policies/racket-preferred --skill racket-preferred -p --no-lockfile
# every project
bunx skills@1.12.2 add rsenna/rs-agent-plugin/policies/racket-preferred --skill racket-preferred -g --no-lockfile
```

**Both together:** run both commands above for the desired scope (`-p` or `-g`),
or bulk-install the bundled skills via [AGENTS.md](AGENTS.md#installation) and
add `racket-preferred` separately.

**Removal** (removing `racket-preferred` leaves `racket-development` in place):

```bash
bunx skills@1.12.2 remove racket-preferred -p   # or -g for global
bunx skills@1.12.2 remove racket-development -p # or -g for global
```

If `racket-development` was linked via the clone recipe under a custom
`AGENT_SKILLS_ROOT`, remove `"$AGENT_SKILLS_ROOT/racket-development"` directly
(`skills remove -g` does not scan custom roots).

**Discovery limitations:**

- `racket-preferred` lives under `policies/racket-preferred/` with
  `metadata.internal: "true"`, so default bulk installs (`--skill '*'`,
  `--full-depth`, or the clone recipe in [AGENTS.md](AGENTS.md#installation))
  leave it inactive. Explicit internal-skill inclusion (such as
  `INSTALL_INTERNAL_SKILLS=1`) overrides `metadata.internal`.
- Some harnesses show skill names without descriptions and need an extra
  instruction line (see [the policy README](policies/racket-preferred/README.md));
  remove that line when uninstalling the preference.
- `racket-preferred` is a soft preference and harnesses do not follow it every
  time.

See [AGENTS.md#installation](AGENTS.md#installation) for installer mechanics and
compatibility, and
[the Racket design decision](decisions/2026-12-28-racket-development-skills.md)
for verified harness limits.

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

This repo maintains a queryable knowledge graph of its codebase. See
[AGENTS.md](AGENTS.md#installation) for setup and usage.

#### Queries

The graph supports queries about components and their relationships.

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
