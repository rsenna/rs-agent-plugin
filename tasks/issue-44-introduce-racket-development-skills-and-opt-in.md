# Issue #44 — Racket development skills and opt-in preference

## Tasks

Dependency order: Task 1 establishes the evidence-based design; Tasks 2 and 3 implement independent capabilities; Task 4 documents and verifies installation; Task 5 evaluates behavior and completes the privacy/acceptance review. Do not add a dependency or change CI/secrets without maintainer approval.

**Quality gate:** every "quality gate" below means all steps under "Quality Gate" in `AGENTS.md`, as written at the time of the run, including the `graphify-out/GRAPH_REPORT.md` title check.

**Delivery:** one PR per task, following `fix-mapped-issue`. This departs from the issue's "single focused PR" definition of done, by maintainer decision. Each task branches from `main` once its dependencies are merged.

- [x] **1 — Evaluate activation options and record the architecture** — ✅ merged (#48)
  - Acceptance: compare the existing policy stub, both documented installers, and native skill/rule discovery across the target harnesses; choose a minimal approach that keeps Racket expertise separate from the opt-in preference and documents verified limits in an ADR. The preference must be placed where no ordinary bulk install picks it up: not under `skills/` or `.agents/skills/` (both scanned by the Python recipe), and not discovered by `bunx skills add --skill '*'`, with or without `--full-depth`.
  - Verify: support claims are evidence-backed and all issue constraints are addressed; in isolated temporary environments, run both documented installers against a placeholder at the chosen location and confirm neither installs it; run the quality gate.
  - Files: `decisions/YYYY-MM-DD-racket-development-skills.md`, `policies/racket-preferred/README.md`
- [x] **2 — Add Racket development guidance and an executable reference** — ✅ merged (#50)
  - Acceptance: add a discoverable, concise `racket-development` skill, reference authoring guide, and one original standalone example with assertions; the expertise does not imply a language preference. The skill conforms to the [Agent Skills specification](https://agentskills.io/specification). Its `description` says it must be read before writing or changing Racket code, and it gives agents a terminal-only way to check APIs and validate code.
  - Verify: validate APIs against Racket documentation/version; run `raco make`, `raco test`, and the example, plus the quality gate.
  - Files: `skills/racket-development/SKILL.md`, `skills/racket-development/references/`
  - Depends on: Task 1
- [x] **3 — Implement an independently selectable Racket preference** 🔒ask-first — ✅ merged (#51)
  - Acceptance: implement the chosen preference so it can be enabled globally or per project, is discoverable before language selection, remains opt-in under bulk skill installation, and can be removed without removing Racket expertise or affecting other projects. Follow the wording requirements in the ADR: a mandatory-read `description`, and a body whose exceptions are concrete, with no open-ended judgement such as "when technically appropriate" or "trivial". Its exceptions include explicit user or repository requirements, existing application languages, one-line commands, bootstrapping, ecosystem dependencies, deployment constraints, interoperability and other technical advantages, each in concrete form; the ADR's wording requirements are normative. Prefer Racket for new work, including short scripts that call other programs; leave one-line commands and bootstrapping as shell, preserve existing application languages, follow user/repository requirements, avoid preference-only rewrites, consult the development skill when available, and explain substantial departures. Pause for approval before adding dependencies or changing CI/secrets.
  - Verify: demonstrate isolated global/project-local activation and removal without editing actual operator configuration, and confirm that a bulk install through each installer leaves the preference inactive; run the quality gate.
  - Files: `policies/racket-preferred/`, selected skill/rule artifacts
  - Depends on: Task 1
- [ ] **4 — Document installation, activation, and removal**
  - Acceptance: add to the README tested copy-paste instructions for each capability alone or together, global and project-local preference, removal, and discovery limitations; keep installer mechanics and compatibility in `AGENTS.md#installation`, linked from the README.
  - Verify: test documented flows in isolated temporary environments; confirm existing installation paths still work and no unrelated configuration is changed; run the quality gate.
  - Files: `README.md`, `AGENTS.md`, relevant skill/policy documentation
  - Depends on: Tasks 2 and 3
- [ ] **5 — Record behavioral evaluations and complete acceptance review**
  - Acceptance: add reusable language-selection prompts, including at least the ten in the issue's evaluation table with their expected behaviour, and initial results. Run every evaluation with agent memory and memory retention off and in a fresh directory, record how that was ensured, run each prompt at least three independent times per configuration and harness, and report successes over total. Give each configuration its own temporary user configuration root (`HOME` and any harness-specific config directory), carrying over only what authentication needs, and verify which skills and rules are visible before running it; where a harness cannot be isolated that way, record the result as not isolated. Cover six configurations: neither capability; global expertise only; local preference only; both local; global expertise plus preference in another project; both global. Record harness/model, scope, discovery, invocation, selected language, and compile/test results; exercise at least one harness end-to-end, note other harness limitations, and privacy-review public/generated artifacts.
  - Verify: confirm issue acceptance criteria, installation behavior, and privacy constraints; run applicable Racket checks and the quality gate.
  - Files: evaluation prompts/results, affected generated artifacts
  - Depends on: Tasks 2–4
