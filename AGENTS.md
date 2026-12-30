# Agent Operations Guide

## Branch
- **Base branch:** `main`
- Always create feature branches via `skills/pull-request-process/pr.sh start <branch>` (never reuse the shared checkout).

## Quality Gate
Run these before every push:
1. `find skills -name '*.sh' -print0 | xargs -0 shellcheck` — keep shell scripts lint-clean.
2. `mise exec -- uv lock --check` and `mise exec -- npm ci --ignore-scripts --no-audit --no-fund` — verify the Python and Node dependency locks.
   Then verify the skill manifest and installed content without modifying them:

   ```bash
   mise exec -- ./node_modules/.bin/skills sync --frozen-lockfile --dry-run --no-gitignore -a github-copilot -y
   mise exec -- python - <<'PY'
   import json, subprocess, sys
   from pathlib import Path

   with open("package.json") as f:
       sources = json.load(f)["skills"]
   with open("skills-lock.json") as f:
       locked = json.load(f)["skills"]
   declared = {}
   for source in sources:
       for name in source["skills"]:
           if name in declared:
               sys.exit(f"Duplicate skill declaration: {name}")
           declared[name] = (source["source"], source["ref"])
   if declared.keys() != locked.keys():
       sys.exit("Skill declarations and lock entries differ")
   for name, (source, ref) in declared.items():
       entry = locked[name]
       if (entry.get("source"), entry.get("ref"), entry.get("commit")) != (source, ref, ref) or not entry.get("computedHash"):
           sys.exit(f"Invalid lock entry: {name}")
   result = subprocess.check_output(["./node_modules/.bin/skills", "list", "--json"], text=True)
   installed = {skill["name"]: skill for skill in json.loads(result)}
   bad = []
   for name in declared:
       skill = installed.get(name, {})
       canonical = Path(".agents/skills") / name
       if (skill.get("status") != "tracked" or not (canonical / "SKILL.md").is_file()
               or Path(skill.get("path", "")).resolve() != canonical.resolve()):
           bad.append(name)
   if bad:
       sys.exit("Skill integrity check failed: " + ", ".join(bad))
   print("All declared skills match their locks and installed content.")
   PY
   ```

   The integrity check requires installed upstream skills and full commit SHAs in each manifest `ref`; see Installation below.
3. `mise exec -- uv run --locked graphify update .` — refresh the committed graph artifacts (`graphify-out/graph.json`, `graphify-out/GRAPH_REPORT.md`) using the `graphifyy` version locked in `uv.lock`.
   - If doc-only changes skipped topology updates, the tool reports that it left the outputs untouched; commit the log-friendly message alongside source edits.
   - **Check `graphify-out/GRAPH_REPORT.md`'s title line (`head -1`).** `graphify` names it after the real (symlink-resolved) working-directory basename, which under this repo's worktree-per-branch workflow (see "Worktrees, not the shared checkout" in the `pull-request-process` skill) is always the branch/worktree directory name, never `rs-agent-plugin`. If it's wrong, hand-correct just that one line to `# Graph Report - rs-agent-plugin  (<date graphify printed>)` before committing — always fix it, every time it's touched; don't leave it wrong and tell reviewers it's a known limitation (that produced an inconsistent "won't fix on one PR, hand-fixed on the next" result in practice — see PR #34 vs #35).
4. `find skills -name '*.rkt' -print0 | xargs -0 mise exec -- raco make` and `find skills -name '*.rkt' -print0 | xargs -0 mise exec -- raco test` — compile and test Racket sources with the full Racket distribution pinned in `mise.toml`; see Installation below. The subprocess tests also need Unix, with `/bin/sh` and `/bin/kill`.

If a new language/tooling shows up, extend this list rather than skipping the gate.

### One-time setup: graphify merge driver

`graphify-out/graph.json`/`GRAPH_REPORT.md` are generated, so a textual 3-way merge between branches that each regenerated them conflicts even when nothing meaningful diverged. `.gitattributes` routes both through a custom merge driver (`skills/repo-standard/graphify-merge-driver.sh`) that regenerates instead of diffing — see [the design doc](decisions/2026-10-26-graphify-merge-driver-design.md). Registration is local git config, not something a commit can ship — run once per clone, resolving the install root the same way the README's install recipe does, and quoting the resolved path (git runs the registered command through a shell, so an unquoted path with a space or shell metacharacter either fails to launch or gets interpreted as shell syntax):

```bash
if [ -n "${AGENT_SKILLS_ROOT:-}" ]; then
  SKILLS_ROOT="$AGENT_SKILLS_ROOT"
elif [ -d "./.agents/skills/repo-standard" ]; then
  SKILLS_ROOT="$PWD/.agents/skills"
else
  SKILLS_ROOT="$HOME/.agents/skills"
fi
DRIVER="$SKILLS_ROOT/repo-standard/graphify-merge-driver.sh"
git config merge.graphify.driver "'$DRIVER' %O %A %B %P"
```

The driver is best-effort, not a substitute for the gate: always rerun the locked Graphify update after any merge, same as step 3 above. It calls whichever `graphify` is on `PATH`; run the merge as `mise exec -- uv run --locked git merge ...` to give it the locked version.

## Identity & Secrets
`pr.sh` fetches the agent's git/gh identity fresh from Doppler on every invocation (`doppler secrets get GHUB_AGENT_PATC`/`GHUB_AGENT_USERNAME`/`GHUB_AGENT_EMAIL`, project/config from `PR_BOT_DOPPLER_PROJECT`/`PR_BOT_DOPPLER_CONFIG`, both required in the private environment) — never the ambient `gh auth`/git identity. Authenticate the `doppler` CLI in your environment (e.g. `doppler login`, or a configured service token) so those secrets are reachable; `pr.sh` dies loudly rather than falling back if they aren't.

## Code Review Workflow
1. Branch: `BASE=main pr.sh start feature/<slug>` — cd into printed path.
2. Implement + lint.
3. Gate: run the quality gate steps above.
4. Self-review: set `BASE_BRANCH=main`, `BASE_SHA="$(git merge-base HEAD "origin/$BASE_BRANCH")"`, and `HEAD_SHA="$(git rev-parse HEAD)"`. Invoke `requesting-code-review` and dispatch its `code-reviewer.md` template to inspect `git diff "$BASE_SHA..$HEAD_SHA"`; see `pull-request-process` step 3.
5. Push: `BASE=main REVIEWED=1 pr.sh push feature/<slug>`.
6. Open PR: `BASE=main pr.sh open "<title>" body.md` — stop after opening.
7. Address review threads via `pr.sh threads` + `pr.sh reply`, re-running the gate and self-review before every push.
8. Cleanup once merged/abandoned: run `pr.sh cleanup` from the worktree.

## Repo Notes
- No manifest for repository-owned skills: README's install recipe scans `skills/*/SKILL.md` directly (default root `$HOME/.agents/skills`, override via `AGENT_SKILLS_ROOT`) rather than reading a separately-maintained list. A skill only needs a `SKILL.md` in `skills/<name>/` to be picked up.
- Upstream skill dependencies are declared and pinned in `package.json` and `skills-lock.json`; see Installation below.
- Also installable via [vercel-labs/skills](https://github.com/vercel-labs/skills) (`bunx skills add rsenna/rs-agent-plugin ...`, or `npx skills` without Bun) — verified against the real repo: it discovers all skills correctly, and a global install already de-duplicates via symlinks back to `~/.agents/skills` (project-local installs root at `./.agents/skills` instead). Each `SKILL.md` resolves its own plumbing scripts relative to wherever it was actually loaded from, rather than hardcoding an install root, so both installers (and any other that follows the same `skills/<name>/SKILL.md` layout) work without edits.

## Installation

Clone the repository into a persistent location and install
[mise](https://mise.jdx.dev/), then install the pinned tools and sync upstream
skills:

**Warning:** `skills sync` can replace existing project-local skills in
`.agents/skills` or selected agent directories without prompting. Inspect and
back up any matching skills before syncing; continue only if replacement is
acceptable.

```bash
mise install node python uv racket
mise exec -- npm ci --ignore-scripts
mise exec -- uv sync --locked
mise exec -- ./node_modules/.bin/skills sync --frozen-lockfile --no-gitignore -y
```

Installing Racket takes several minutes and about 1 GB: `mise` provides Minimal
Racket, and a post-install step adds the full distribution. If that step fails,
rerun it with `mise install --force racket`.

`.python-version` and `mise.toml` pin the same Python interpreter. Select agent
targets with `-a <agent>` if auto-detection is unsuitable. Generated links for
the pinned skills under root-level agent `skills/` directories are ignored.

To install this repo's skills and synced upstream skills globally, run this from
the persistent clone, not a temporary worktree:

```bash
mise exec -- python - <<'PY'
import json, os, pathlib
root = pathlib.Path.cwd()
default_root = pathlib.Path.home() / ".agents" / "skills"
install_root = pathlib.Path(os.environ.get("AGENT_SKILLS_ROOT") or default_root)
install_root.mkdir(parents=True, exist_ok=True)
# From .agents/skills, link only the declared upstream dependencies: anything else
# there was installed for this clone alone and must not become global.
declared = [n for s in json.loads((root / "package.json").read_text())["skills"] for n in s["skills"]]
skill_mds = sorted((root / "skills").glob("*/SKILL.md"))
for name in declared:
    md = root / ".agents" / "skills" / name / "SKILL.md"
    if md.is_file():
        skill_mds.append(md)
    else:
        print(f"Skipping unsynced dependency: {name}")
for skill_md in skill_mds:
    skill_dir = skill_md.parent
    target = install_root / skill_dir.name
    if target.is_symlink() and not target.exists():
        print(f"Skipping dangling skill link: {target}; inspect and remove it before retrying")
        continue
    if target.exists() or target.is_symlink():
        print(f"Skipping existing skill: {target}")
        continue
    try:
        target.symlink_to(skill_dir)
    except FileExistsError:
        print(f"Skipping concurrently installed skill: {target}")
PY
```

Set `AGENT_SKILLS_ROOT` for agents using another skill directory. Existing and
dangling links are never removed automatically. The scan includes
`hindsight-homelab`; restart the agent to refresh its catalog.
Existing global skills are not updated by this recipe: inspect their source
and version before use. In particular, replace an older global reviewer only
after confirming the replacement with the user; otherwise it may still contain
the restriction described below.

Alternatively, `bunx skills add rsenna/rs-agent-plugin --skill '*' -a claude-code -a opencode -g`
installs repository skills through the skills CLI. **It replaces installed skills
with matching names**; check `bunx skills list -g` (or `-p` for project scope)
first. Do not use `--all` unless every supported agent is intended. This route
does not install the upstream dependencies: sync them and run the Python recipe
above separately.
The CLI uses frontmatter names, while the Python recipe uses directory names:
`clawhub.obsidian-cli` and `clawhub.obsidian-bases` become
`obsidian-official-cli` and `obsidian-bases` with the CLI, so using both
installers can create two copies of each.

Opt-in policy skills under `policies/` (such as `racket-preferred`) are marked
`metadata.internal: "true"` and live outside `skills/`, so neither the Python
recipe nor `bunx skills@1.12.2 add ... --skill '*'` (with or without
`--full-depth`) installs them by default; explicit internal-skill inclusion
(for example `INSTALL_INTERNAL_SKILLS=1`) overrides `metadata.internal`.
Install them explicitly by policy path and `--skill`, and remove them by
installed skill name (`skills remove <name> -p` or `-g`, not by policy path or
`--skill`), always passing `-p` or `-g` so a `scope: global` CLI setting does
not override the target. Inside a clone of this repository, pass `--no-lockfile`
to `add` so `skills-lock.json` is not modified and the integrity check stays
green.

Upstream skill revisions are in `package.json`; refresh `skills-lock.json` with
`mise exec -- ./node_modules/.bin/skills sync --no-frozen-lockfile --no-gitignore -y`
after changing them. Review upstream instructions before updating. The pinned
`requesting-code-review` revision predates the template restriction on additional
reviewers; do not reintroduce that restriction when upgrading. Synced files can
be replaced by updates, including when accessed through global symlinks.
The skills.sh security report may still show its skill-level warning;
check the pinned files rather than assuming the warning covers this revision.

Use `mise exec -- uv run --locked graphify update .` to refresh the graph.
`graphify query`, `path`, and `explain` can likewise be run through
`mise exec -- uv run --locked graphify`; run merges through that environment
when the Graphify merge driver is installed.

## Documentation Expectations
- README stays tool-agnostic; for deeper operational detail update this file.
- Specs under `decisions/` capture historical design decisions; update them if renames change recorded identifiers.
