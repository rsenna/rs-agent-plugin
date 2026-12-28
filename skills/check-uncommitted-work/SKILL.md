---
name: check-uncommitted-work
description: Audit a shared Git checkout for branch drift and uncommitted, untracked, or ignored paths, then classify each item conservatively. Use at session start when the shared checkout may contain stray work, or when asked to check for uncommitted work.
---

# Check Uncommitted Work

Run this audit from the repository's shared checkout, not from a task worktree. Resolve the script beside this skill file. Usage:

    A=<this-skill's-own-directory>/check-uncommitted-work.sh
    "$A"

The script is read-only. It compares the current branch with the target of origin/HEAD, including whether the local default branch is behind, ahead of, or diverged from its origin ref. For a non-default branch, it checks ancestry, cherry-picked patches, and squash-equivalent changes before deciding whether the work is already integrated; uncertain cases are marked for review. It lists changed, untracked, and ignored paths individually, expanding ignored directories so nested files receive their own classification. A linked Git worktree is rejected as the audit's starting checkout so a task branch cannot be mistaken for the shared checkout.

The audit also inventories all Git worktrees and reports each path, branch, lock/prunable markers, and whether it has local or ignored state. It does not remove or clean worktrees. For stale-worktree classification and cleanup, hand off to the `git-branch-hygiene` skill, which inspects work before removal and requires explicit confirmation. If `origin/HEAD` is unset, configure it with `git remote set-head origin --auto`; the audit does not guess a default branch or fetch.

## Classify each path

- KNOWN_NOISE: path matches one of the built-in local-tool patterns or a user pattern. Built-ins cover .pi/ and .skillkit/.
- REVIEW: open the file and inspect its content and status before deciding. Classify substantive task output, docs, or code as real work; if its purpose or ownership remains uncertain, call it ambiguous and ask the user. A filename, age, or status alone is not enough to decide.
- Root AGENTS.md and CLAUDE.md changes stay REVIEW by default because they may be legitimate user edits. If inspection confirms a machine-specific Available Skills rewrite, treat it as known tool noise; users who consistently want those paths categorized as noise can add patterns explicitly.

User patterns are additional Bash glob patterns, one per line, relative to the repository root, in XDG_CONFIG_HOME/check-uncommitted-work/noisy-paths or, when XDG_CONFIG_HOME is unset, $HOME/.config/check-uncommitted-work/noisy-paths. Blank lines and lines whose first character is # are ignored. For example, a custom pattern could be cache/tool-output/*.

Patterns only classify paths; they never delete, stash, restore, or otherwise change checkout state. Do not treat KNOWN_NOISE as permission to discard anything.

## Triage and recovery

Report each path and its evidence as **real work**, **tool noise**, or **ambiguous**. Inspect tracked changes (both staged and unstaged), untracked and ignored contents before deciding; matching a noise pattern alone is not proof that a path is disposable. Ask the user about ambiguous ownership or intent. Exact-path references in issues, PRs or comments, when available, are supporting evidence, not proof; a missing reference does not make a file noise.

- **Real work:** explain what should be preserved and ask for approval to recover it. Use `pull-request-process` to create a fresh worktree from the current remote default branch; do not commit on the shared checkout's incidental branch. Transfer only the approved changes, including deletions, binary files and any distinct staged/unstaged changes, without overwriting existing work. Compare the resulting diff and file contents to the originals with the user before shipping through that skill. Keep the originals until the user confirms recovery.
- **Tool noise:** recommend a path-specific stash rather than deletion. Explain that stashing changes the checkout, and obtain explicit approval for the exact paths and command first. Use literal pathspecs, for example `git --literal-pathspecs stash push --include-untracked -- "$path"`; use `--all` instead of `--include-untracked` when approved ignored files must be included. A directory path selects its contents recursively, so obtain separate approval for every included item before stashing a directory. Verify the stash contains the intended files and be aware Git does not preserve empty directories. Never stash unrelated paths. Suggest a targeted `.gitignore` entry for recurring untracked artifacts; ignore rules do not stop rewrites of tracked files.
- **Ambiguous:** show the relevant status and content evidence, ask the user, and leave the state untouched. Do not treat ambiguity as permission to stash, overwrite or discard.

## Restore the shared checkout

Offer restoration only after the user has verified that recoverable changes and committed branch work are safely preserved, separately confirms switching and fast-forwarding, and confirms that the checkout and its branch refs will remain quiescent for the entire operation. Stop other Git operations and all processes that may write there, including editors, watchers and background jobs, before invoking the helper. If the user cannot ensure this, do not run it.

The three flags represent those explicit user decisions; an agent must not supply them merely because an audit ran. **Quiescence is an attestation, not an enforceable lock.** Git can remove an empty directory or advance the wrong branch if another process changes the checkout after a safety check. Explain this residual risk before asking for confirmation. With approval, from the shared checkout:

    R=<this-skill's-own-directory>/restore-shared-checkout.sh
    "$R" --confirm-extracted --confirm-restoration --confirm-quiescent

This verifies `origin/HEAD` against the remote's advertised default, fetches its commit without applying configured ref mappings, replacing the existing tracking ref or pruning tags, then switches to the existing local default branch and fast-forwards it. Automatic maintenance is disabled for fetch and merge to preserve recovery history. It refuses Git repository-state environment overrides, replacement refs or grafts, a rewritten remote, detached HEAD, linked worktrees, existing `ORIG_HEAD`, in-progress Git operations or resolve-undo metadata, any tracked, untracked or ignored state, nested Git metadata, special filesystem entries, empty directories, submodules (including in destination trees), index flags that can hide changes, symbolic tracking refs, missing or stale default branches, and current or local-default commits not ancestral to the fetched default. It conservatively requires manual review when `core.autocrlf` is enabled or tracked files have explicit `text`, `eol`, `filter`, `ident` or `working-tree-encoding` attributes: Git normalization can hide changes in the original bytes. It checks tracked content using a temporary index and checks executable-bit changes even when `core.fileMode` is false; on filesystems that cannot reliably represent those bits, this may require manual review. `ORIG_HEAD` may be the only reference to earlier work; inspect and preserve it before deciding how to proceed. It rechecks local state, including after merge hooks run, and prevents overwriting ignored files during checkout and fast-forward. It rechecks the remote before and after the fast-forward, but the remote may still advance after the last check.

Restoration is not transactional: a failure can leave the checkout switched or fast-forwarded. The tracking ref advances only after the switch, fast-forward and checks succeed; if its expected-old-value update fails, the checkout may already have advanced. Review the reported state before retrying. This is intentionally stricter than the audit's patch-equivalence detection: squash-merged or cherry-picked branches need manual review. Preserve and move or stash remaining state with separate user approval; do not delete it to make the command pass. Git may also refuse a switch when another worktree holds the default branch. If any check fails, stop and surface the reason; never force the switch or reset.
