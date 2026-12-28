# Graph Report - rs-agent-plugin  (2026-12-28)

## Corpus Check
- 60 files · ~53,818 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 16 file(s) not represented in the graph (top: (none) 6, .fish 3, .dir 2)

## Summary
- 496 nodes · 589 edges · 53 communities (33 shown, 20 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `9ded9bf4`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- Obsidian CLI
- Agent Operations Guide
- Obsidian Bases Skill
- graphify as a standard dev-process artifact: `.gitignore` requirement design
- project.yml
- Functions Reference
- opencode
- pr.sh
- repo-standard.sh
- Starter content for `scaffold`
- issue.sh
- OPNsense API — lessons learned
- Decision
- Pull Request Process
- PatchMon API - lessons learned
- check-uncommitted-work.sh
- Doppler CLI - local access + secret injection
- Fix Mapped Issue
- Git Branch Hygiene
- issue-enrichment.md
- OPNsense administration via REST API
- test-check-uncommitted-work.sh
- Map Issue → Tasks
- test-repo-standard.sh
- cubic.yaml
- audit.sh
- PatchMon administration via REST API
- Check Uncommitted Work
- graphify-merge-driver.sh
- Issue #10 — issue.sh/pr.sh: no sanctioned way to create a new issue under the bot identity
- Issue #14 — pr.sh worktrees should not live alongside personal repos
- Issue #30 — Add a check-uncommitted-work skill
- Issue #33 — Cross-project skill management
- Issue #37 — Adapt skill install and publishing to OpenViking
- Issue #3 — Design: cross-repo doc/folder standard (repo.toml stage tiers) + repo-standard skill
- Issue #9 — repo-standard-design: make repos agent-agnostic by default (Claude, Copilot, others)
- opn-api.sh
- patchmon-api.sh
- package.json
- Issue #44 — Racket development skills and opt-in preference
- Racket development expertise and opt-in preference
- restore-shared-checkout.sh
- Shared Hindsight memory
- rs-agent-plugin-tools
- Racket development
- Racket references

## God Nodes (most connected - your core abstractions)
1. `pr.sh script` - 14 edges
2. `issue.sh script` - 12 edges
3. `log()` - 12 edges
4. `create_required_path()` - 11 edges
5. `die()` - 10 edges
6. `repo-standard.sh script` - 10 edges
7. `die()` - 9 edges
8. `cmd_open()` - 8 edges
9. `run_audit()` - 8 edges
10. `write_file_if_missing()` - 8 edges

## Surprising Connections (you probably didn't know these)
- None detected - all connections are within the same source files.

## Import Cycles
- None detected.

## Communities (53 total, 20 thin omitted)

### Community 0 - "Obsidian CLI"
Cohesion: 0.06
Nodes (32): Advanced Features, Basic File Management, Bookmarks, Command Palette, Command Structure, Core Patterns, Daily Notes, Daily Notes and Tasks (+24 more)

### Community 1 - "Agent Operations Guide"
Cohesion: 0.06
Nodes (31): Agent Operations Guide, Branch, Code Review Workflow, Documentation Expectations, Identity & Secrets, Installation, One-time setup: graphify merge driver, Quality Gate (+23 more)

### Community 2 - "Obsidian Bases Skill"
Cohesion: 0.07
Nodes (30): Cards View, Common Formula Errors, Complete Examples, Daily Notes Index, Date Arithmetic, Default Summary Formulas, Duration Type, Embedding Bases (+22 more)

### Community 3 - "graphify as a standard dev-process artifact: `.gitignore` requirement design"
Cohesion: 0.18
Nodes (11): Audit behavior, Change to `repo-standard`, Context, Denylist vs allowlist, graphify as a standard dev-process artifact: `.gitignore` requirement design, Out of scope, Required-paths table, Rollout in this repo (+3 more)

### Community 4 - "project.yml"
Cohesion: 0.08
Nodes (25): activation_command, activation_command_timeout, added_modes, agent_interface, default_modes, encoding, excluded_apis, excluded_tools (+17 more)

### Community 5 - "Functions Reference"
Cohesion: 0.08
Nodes (23): Any Type Functions, Date Arithmetic, Date Functions & Fields, Duration Type, File Functions, Functions Reference, Global Functions, Link Functions (+15 more)

### Community 6 - "opencode"
Cohesion: 0.08
Nodes (23): OPENCODE_API_KEY, types, jobs, opencode, name, on, issue_comment, pull_request_review_comment (+15 more)

### Community 7 - "pr.sh"
Cohesion: 0.26
Nodes (22): _bot_secret(), cmd_checks(), cmd_cleanup(), cmd_close(), cmd_comment(), cmd_comment_delete(), cmd_open(), cmd_push() (+14 more)

### Community 8 - "repo-standard.sh"
Cohesion: 0.26
Nodes (21): check_graphify_gitattributes_behavior(), check_graphify_gitignore_behavior(), copy_specify_from_reference(), create_agents(), create_changelog(), create_dir_with_gitkeep_if_missing(), create_dot_gitattributes(), create_dot_gitignore() (+13 more)

### Community 9 - "Starter content for `scaffold`"
Cohesion: 0.10
Nodes (21): `AGENTS.md`, `audit` — read-only compliance check, `CHANGELOG.md`, Example session, `.gitattributes`, `.gitignore`, Guardrails, in-progress / released style (+13 more)

### Community 10 - "issue.sh"
Cohesion: 0.26
Nodes (17): assert_issue_number(), cmd_close(), cmd_comment(), cmd_create(), cmd_fetch(), cmd_json(), cmd_label(), cmd_reset_mapping() (+9 more)

### Community 11 - "OPNsense API — lessons learned"
Cohesion: 0.14
Nodes (13): Config backups are cheap insurance, Contents, Endpoint shape and discovery, Finding the API in the first place, OPNsense API — lessons learned, Reading and writing multi-select fields, Save vs. apply, Settings with no API at all (+5 more)

### Community 12 - "Decision"
Cohesion: 0.22
Nodes (9): Context, Decision, graphify-out merge conflicts: a regenerate-not-merge driver, Known limitation: driver registration is local, not shippable, Out of scope, Rollout in this repo, Safety: never produce a worse outcome than before, Why a driver, not `-X ours`/`-X theirs` (+1 more)

### Community 13 - "Pull Request Process"
Cohesion: 0.18
Nodes (10): Agent identity, not the personal one, Commands (verified), Guardrails (never violate), Parent Issue label gate (mapped-task PRs), Portability — read the project's specifics first, Pull Request Process, The process, TODO comments (+2 more)

### Community 14 - "PatchMon API - lessons learned"
Cohesion: 0.25
Nodes (7): Destination `config` field shapes (from Go source, not docs), Endpoints confirmed working (some undocumented), Patch policies don't schedule themselves, `/patching/trigger` request shape (undocumented, from `patching.go`), PatchMon API - lessons learned, Policy assignment coverage is easy to get wrong silently, Two unrelated auth schemes - don't mix them up

### Community 15 - "check-uncommitted-work.sh"
Cohesion: 0.52
Nodes (6): branch_is_integrated(), fail(), is_known_noise(), report_path(), report_worktree(), check-uncommitted-work.sh script

### Community 16 - "Doppler CLI - local access + secret injection"
Cohesion: 0.29
Nodes (6): Doppler CLI - local access + secret injection, Nested-shell quoting gotcha, Read-only vs read/write tokens, Reading secrets into a command, Scoping automation to less than "the whole project", Setting up local access from a token the user gives you

### Community 17 - "Fix Mapped Issue"
Cohesion: 0.29
Nodes (6): Close it (step 6), Close-out comment template, Do this (per task, until the issue is done), Fix Mapped Issue, Guardrails (never violate), Portability — read the project's specifics first

### Community 18 - "Git Branch Hygiene"
Cohesion: 0.29
Nodes (6): Common rationalizations, Core principle, Git Branch Hygiene, Step 1: Run the audit, Step 2: Resolve every NEEDS A DECISION and DIRTY WORKTREE item first, Step 3: Execute

### Community 19 - "issue-enrichment.md"
Cohesion: 0.29
Nodes (6): Acceptance criteria, Analysis, Context & affected areas, Non-goals / out of scope, Open questions, Task breakdown

### Community 20 - "OPNsense administration via REST API"
Cohesion: 0.29
Nodes (6): Before changing anything, Discovering the right endpoint, Getting access, OPNsense administration via REST API, Quick-reference gotchas (see references/lessons-learned.md for full detail), Working examples

### Community 21 - "test-check-uncommitted-work.sh"
Cohesion: 0.62
Nodes (6): assert_contains(), fail(), init_repo(), init_restore_guard(), run_audit(), test-check-uncommitted-work.sh script

### Community 22 - "Map Issue → Tasks"
Cohesion: 0.33
Nodes (5): Boundaries, Do this, Filing a follow-up issue, Map Issue → Tasks, Review before posting

### Community 23 - "test-repo-standard.sh"
Cohesion: 0.73
Nodes (5): assert_contains(), fail(), run_expect_fail(), run_expect_ok(), test-repo-standard.sh script

### Community 24 - "cubic.yaml"
Cohesion: 0.40
Nodes (4): files, reviews, ignore, version

### Community 25 - "audit.sh"
Cohesion: 0.40
Nodes (4): DIRTY, NEEDS_DECISION, SAFE, audit.sh script

### Community 26 - "PatchMon administration via REST API"
Cohesion: 0.40
Nodes (4): Before wiring up anything automated, Getting access, PatchMon administration via REST API, The core model

### Community 27 - "Check Uncommitted Work"
Cohesion: 0.40
Nodes (4): Check Uncommitted Work, Classify each path, Restore the shared checkout, Triage and recovery

### Community 38 - "package.json"
Cohesion: 0.33
Nodes (6): devDependencies, skills@1.12.2, name, private, skills, skills

### Community 45 - "Racket development expertise and opt-in preference"
Cohesion: 0.09
Nodes (20): Alternatives considered, Changes tried, Consequences, Decision, Design-time evidence (#48, #49), Development skill trial, Implications for future policies, Installers (+12 more)

### Community 48 - "restore-shared-checkout.sh"
Cohesion: 0.80
Nodes (4): check_checkout(), check_tracked_contents(), fail(), restore-shared-checkout.sh script

### Community 49 - "Shared Hindsight memory"
Cohesion: 0.13
Nodes (13): Consequences, Context, Decision, Shared memory across agent sessions, Status, 1. Check the destination before each invocation, 2. Bank and tag schema, 3. Three kinds of content (+5 more)

### Community 51 - "Racket development"
Cohesion: 0.25
Nodes (7): Automation and integration, Before writing Racket, Check APIs from a terminal, Idioms, Racket development, References, Validate before reporting success

## Knowledge Gaps
- **4 isolated node(s):** `DIRTY`, `NEEDS_DECISION`, `SAFE`, `rs-agent-plugin-tools`
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 308 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **20 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `repo-standard` connect `Starter content for `scaffold`` to `Agent Operations Guide`?**
  _High betweenness centrality (0.013) - this node is a cross-community bridge._
- **What connects `DIRTY`, `NEEDS_DECISION`, `SAFE` to the rest of the system?**
  _4 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `Obsidian CLI` be split into smaller, more focused modules?**
  _Cohesion score 0.06060606060606061 - nodes in this community are weakly interconnected._
- **Why does `Obsidian Bases Skill` connect `Obsidian Bases Skill` to `Functions Reference`?**
  _High betweenness centrality (0.009) - this node is a cross-community bridge._
- **Should `Agent Operations Guide` be split into smaller, more focused modules?**
  _Cohesion score 0.057057057057057055 - nodes in this community are weakly interconnected._
- **Should `Obsidian Bases Skill` be split into smaller, more focused modules?**
  _Cohesion score 0.06666666666666667 - nodes in this community are weakly interconnected._
- **Should `project.yml` be split into smaller, more focused modules?**
  _Cohesion score 0.07692307692307693 - nodes in this community are weakly interconnected._