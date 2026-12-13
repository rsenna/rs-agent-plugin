# Issue #44 — Racket development skills and opt-in preference

## Tasks

Dependency order: Task 1 establishes the evidence-based design; Tasks 2 and 3 implement independent capabilities; Task 4 documents and verifies installation; Task 5 evaluates behavior and completes the privacy/acceptance review. Do not add a dependency or change CI/secrets without maintainer approval.

- [ ] **1 — Evaluate activation options and record the architecture**
  - Acceptance: compare the existing policy stub, both documented installers, and native skill/rule discovery across the target harnesses; choose a minimal approach that keeps Racket expertise separate from the opt-in preference and documents verified limits in an ADR.
  - Verify: support claims are evidence-backed and all issue constraints are addressed; run `find skills -name '*.sh' -print0 | xargs -0 shellcheck` and `graphify update .`.
  - Files: `decisions/YYYY-MM-DD-racket-development-skills.md`, `policies/racket-preferred/README.md`
- [ ] **2 — Add Racket development guidance and an executable reference**
  - Acceptance: add a discoverable, concise `racket-development` skill, reference authoring guide, and one original standalone example with assertions; the expertise does not imply a language preference.
  - Verify: validate APIs against Racket documentation/version; run `raco make`, `raco test`, and the example, plus `find skills -name '*.sh' -print0 | xargs -0 shellcheck` and `graphify update .`.
  - Files: `skills/racket-development/SKILL.md`, `skills/racket-development/references/`
  - Depends on: Task 1
- [ ] **3 — Implement an independently selectable Racket preference** 🔒ask-first
  - Acceptance: implement the chosen preference so it can be enabled globally or per project, is discoverable before language selection, remains opt-in under bulk skill installation, and can be removed without removing Racket expertise or affecting other projects. Pause for approval before adding dependencies or changing CI/secrets.
  - Verify: demonstrate isolated global/project-local activation and removal without editing actual operator configuration; run `find skills -name '*.sh' -print0 | xargs -0 shellcheck` and `graphify update .`.
  - Files: `policies/racket-preferred/`, selected skill/rule artifacts
  - Depends on: Task 1
- [ ] **4 — Document installation, activation, and removal**
  - Acceptance: update the README with tested copy-paste instructions for each capability alone or together, global and project-local preference, removal, installer compatibility, and discovery limitations.
  - Verify: test documented flows in isolated temporary environments; confirm existing installation paths still work and no unrelated configuration is changed; run `find skills -name '*.sh' -print0 | xargs -0 shellcheck` and `graphify update .`.
  - Files: `README.md`, relevant skill/policy documentation
  - Depends on: Tasks 2 and 3
- [ ] **5 — Record behavioral evaluations and complete acceptance review**
  - Acceptance: add reusable language-selection prompts and initial results covering availability, invocation, and adherence; exercise at least one harness end-to-end, record other harness limitations, and privacy-review public/generated artifacts.
  - Verify: confirm issue acceptance criteria, installation behavior, and privacy constraints; run applicable Racket checks, `find skills -name '*.sh' -print0 | xargs -0 shellcheck`, and `graphify update .`.
  - Files: evaluation prompts/results, affected generated artifacts
  - Depends on: Tasks 2–4
