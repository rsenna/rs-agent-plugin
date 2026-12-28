#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$SCRIPT_DIR/check-uncommitted-work.sh"
RESTORE="$SCRIPT_DIR/restore-shared-checkout.sh"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

assert_contains() {
  local text="$1" expected="$2"
  [[ "$text" == *"$expected"* ]] || fail "expected output to contain '$expected': $text"
}

init_repo() {
  local repo="$TMP_ROOT/$1"
  mkdir -p "$repo"
  git init -q -b main "$repo"
  git -C "$repo" config user.name test
  git -C "$repo" config user.email test@example.invalid
  printf 'cache/\n' > "$repo/.gitignore"
  printf 'base\n' > "$repo/base.txt"
  git -C "$repo" add .gitignore base.txt
  git -C "$repo" commit -qm base
  git -C "$repo" update-ref refs/remotes/origin/main HEAD
  git -C "$repo" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
  printf '%s' "$repo"
}

run_audit() {
  local repo="$1"
  shift
  (cd "$repo" && HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/config" "$@" "$SCRIPT")
}

mkdir -p "$TMP_ROOT/home" "$TMP_ROOT/config/check-uncommitted-work"

# Exact default-branch tip is the only no-drift state.
repo="$(init_repo in-sync)"
out="$(run_audit "$repo" env)"
assert_contains "$out" "Branch state: on default branch and in sync with origin/main"
assert_contains "$out" "Worktrees:"
assert_contains "$out" "For worktree cleanup decisions, use git-branch-hygiene"

# Tracked and untracked work is reported as reviewable path-level state.
repo="$(init_repo mixed-state)"
printf 'modified\n' >> "$repo/base.txt"
printf 'new\n' > "$repo/new-file.txt"
out="$(run_audit "$repo" env)"
assert_contains "$out" " M [REVIEW] base.txt"
assert_contains "$out" "?? [REVIEW] new-file.txt"

# The local default branch must report remote-only commits as drift.
repo="$(init_repo default-behind)"
git -C "$repo" switch -q -c upstream
printf 'upstream\n' >> "$repo/base.txt"
git -C "$repo" commit -qam upstream
git -C "$repo" update-ref refs/remotes/origin/main HEAD
git -C "$repo" switch -q main
out="$(run_audit "$repo" env)"
assert_contains "$out" "local main is behind origin/main by 1 commit(s)"

# The local default branch must report local-only commits as drift.
repo="$(init_repo default-ahead)"
printf 'local\n' >> "$repo/base.txt"
git -C "$repo" commit -qam local
out="$(run_audit "$repo" env)"
assert_contains "$out" "local main is ahead of origin/main by 1 commit(s)"

# The local default branch must report both-sided divergence distinctly from a one-sided drift.
repo="$(init_repo default-diverged)"
printf 'local\n' >> "$repo/base.txt"
git -C "$repo" commit -qam local
git -C "$repo" switch -q -c upstream HEAD~1
printf 'upstream\n' >> "$repo/base.txt"
git -C "$repo" commit -qam upstream
git -C "$repo" update-ref refs/remotes/origin/main HEAD
git -C "$repo" switch -q main
out="$(run_audit "$repo" env)"
assert_contains "$out" "local main and origin/main have diverged (1 remote-only, 1 local-only commit(s))"

# An ancestor branch is recognized as integrated.
repo="$(init_repo ancestry-merged)"
git -C "$repo" switch -q -c feature
printf 'feature\n' > "$repo/feature.txt"
git -C "$repo" add feature.txt
git -C "$repo" commit -qm feature
git -C "$repo" update-ref refs/remotes/origin/main HEAD
out="$(run_audit "$repo" env)"
assert_contains "$out" "work is integrated into origin/main (ancestry or patch-equivalent)"

# A cherry-picked equivalent is recognized even though the source commit is not an ancestor.
repo="$(init_repo cherry-picked)"
git -C "$repo" switch -q -c feature
printf 'feature\n' > "$repo/feature.txt"
git -C "$repo" add feature.txt
git -C "$repo" commit -qm feature
git -C "$repo" switch -q main
printf 'other\n' > "$repo/other.txt"
git -C "$repo" add other.txt
git -C "$repo" commit -qm other
git -C "$repo" cherry-pick feature >/dev/null
git -C "$repo" update-ref refs/remotes/origin/main HEAD
git -C "$repo" switch -q feature
out="$(run_audit "$repo" env)"
assert_contains "$out" "work is integrated into origin/main (ancestry or patch-equivalent)"

# A squash-equivalent patch is recognized even when the source commit is not an ancestor.
repo="$(init_repo squash-merged)"
git -C "$repo" switch -q -c feature
printf 'feature\n' > "$repo/feature.txt"
git -C "$repo" add feature.txt
git -C "$repo" commit -qm feature
printf 'feature two\n' > "$repo/feature-two.txt"
git -C "$repo" add feature-two.txt
git -C "$repo" commit -qm 'feature two'
git -C "$repo" switch -q main
git -C "$repo" merge --squash feature >/dev/null
git -C "$repo" commit -qm 'squash feature'
git -C "$repo" update-ref refs/remotes/origin/main HEAD
git -C "$repo" switch -q feature
out="$(run_audit "$repo" env)"
assert_contains "$out" "work is integrated into origin/main (ancestry or patch-equivalent)"

# Recursively ignored descendants are listed and individually matched against configured patterns.
repo="$(init_repo ignored-descendants)"
mkdir -p "$repo/cache/nested"
printf 'known\n' > "$repo/cache/nested/known.log"
printf 'review\n' > "$repo/cache/nested/unknown.log"
printf 'cache/nested/known.log\n' > "$TMP_ROOT/config/check-uncommitted-work/noisy-paths"
out="$(cd "$repo" && HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/config" TMPDIR="$repo" "$SCRIPT")"
assert_contains "$out" "[KNOWN_NOISE] cache/nested/known.log"
assert_contains "$out" "[REVIEW] cache/nested/unknown.log"
if [[ "$out" == *"check-uncommitted-work."* ]]; then
  fail "audit reported its own temporary status file"
fi

# Inventory reports linked worktrees without changing or removing them —
# both a dirty one (local/ignored state) and a clean one side by side.
repo="$(init_repo worktree-inventory)"
linked="$TMP_ROOT/linked-worktree"
git -C "$repo" worktree add -q -b task-worktree "$linked" HEAD
printf 'leftover\n' > "$linked/leftover.txt"
git -C "$repo" worktree lock "$linked"
clean_linked="$TMP_ROOT/clean-linked-worktree"
git -C "$repo" worktree add -q -b clean-worktree "$clean_linked" HEAD
out="$(run_audit "$repo" env)"
assert_contains "$out" "$repo [main] clean"
assert_contains "$out" "$linked [task-worktree locked] has local or ignored state; review before cleanup"
assert_contains "$out" "$clean_linked [clean-worktree] clean"
assert_contains "$out" "For worktree cleanup decisions, use git-branch-hygiene"
[[ -d "$linked" ]] || fail "audit removed a linked worktree"
[[ -d "$clean_linked" ]] || fail "audit removed a linked worktree"

# A check invoked inside a linked worktree must still refuse to treat it as the shared checkout.
if out="$(cd "$linked" && HOME="$TMP_ROOT/home" XDG_CONFIG_HOME="$TMP_ROOT/config" "$SCRIPT" 2>&1)"; then
  fail "expected linked-worktree invocation to fail"
fi
assert_contains "$out" "this is a linked worktree"

# Restoration requires both explicit attestations and refuses to touch local state.
remote="$TMP_ROOT/restore-remote.git"
git init -q --bare -b main "$remote"
repo="$(init_repo restore)"
git -C "$repo" remote add origin "$remote"
git -C "$repo" push -q origin main
git -C "$repo" switch -q -c old-task
if out="$(cd "$repo" && "$RESTORE" 2>&1)"; then
  fail "restoration succeeded without confirmation"
fi
assert_contains "$out" "confirmation"
if out="$(cd "$repo" && "$RESTORE" --confirm-restoration 2>&1)"; then
  fail "restoration succeeded without extraction attestation"
fi
assert_contains "$out" "confirmation"
if out="$(cd "$repo" && "$RESTORE" --confirm-extracted --confirm-restoration 2>&1)"; then
  fail "restoration succeeded without quiescence confirmation"
fi
assert_contains "$out" "confirmation"
[[ "$(git -C "$repo" branch --show-current)" == old-task ]] || fail "branch changed without quiescence confirmation"
git -C "$repo" push -q origin main:refs/heads/new-default
git --git-dir="$remote" symbolic-ref HEAD refs/heads/new-default
if out="$(cd "$repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration succeeded with a stale origin/HEAD"
fi
assert_contains "$out" "remote default branch"
[[ "$(git -C "$repo" branch --show-current)" == old-task ]] || fail "branch changed with stale origin/HEAD"
git --git-dir="$remote" symbolic-ref HEAD refs/heads/main
git -C "$repo" update-index --assume-unchanged base.txt
printf 'hidden modification\n' >> "$repo/base.txt"
if out="$(cd "$repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration succeeded with an assume-unchanged path"
fi
assert_contains "$out" "index flags"
[[ "$(git -C "$repo" branch --show-current)" == old-task ]] || fail "branch changed with hidden changes"
git -C "$repo" update-index --no-assume-unchanged base.txt
printf 'base\n' > "$repo/base.txt"
printf 'unextracted\n' > "$repo/leftover.txt"
if out="$(cd "$repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration succeeded with unextracted work"
fi
assert_contains "$out" "checkout contains local or ignored state"
[[ "$(git -C "$repo" branch --show-current)" == old-task ]] || fail "branch changed on refusal"
[[ -f "$repo/leftover.txt" ]] || fail "restoration lost local work"
rm "$repo/leftover.txt"
mkdir -p "$repo/cache"
printf 'ignored\n' > "$repo/cache/ignored"
if out="$(cd "$repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration succeeded with ignored state"
fi
assert_contains "$out" "checkout contains local or ignored state"
rm "$repo/cache/ignored"
rmdir "$repo/cache"
mkdir "$repo/empty-directory"
if out="$(cd "$repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration succeeded with an untracked empty directory"
fi
assert_contains "$out" "empty directories"
rmdir "$repo/empty-directory"

# A newer remote default is fetched and fast-forwarded only after both confirmations.
upstream="$TMP_ROOT/restore-upstream"
git clone -q "$remote" "$upstream"
git -C "$upstream" config user.name test
git -C "$upstream" config user.email test@example.invalid
printf 'upstream\n' >> "$upstream/base.txt"
git -C "$upstream" commit -qam upstream
git -C "$upstream" push -q origin main
out="$(cd "$repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"
assert_contains "$out" "restored main"
[[ "$(git -C "$repo" branch --show-current)" == main ]] || fail "did not switch to main"
[[ "$(git -C "$repo" rev-parse HEAD)" == "$(git -C "$upstream" rev-parse HEAD)" ]] || fail "did not fast-forward"
git -C "$repo" update-ref -d ORIG_HEAD

# Local committed work that isn't an ancestor of the current remote stays untouched.
git -C "$repo" switch -q -c unmerged
printf 'not integrated\n' > "$repo/unmerged.txt"
git -C "$repo" add unmerged.txt
git -C "$repo" commit -qm unmerged
if out="$(cd "$repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration succeeded with unintegrated commits"
fi
assert_contains "$out" "current HEAD is not an ancestor"
[[ "$(git -C "$repo" branch --show-current)" == unmerged ]] || fail "branch changed despite unintegrated commits"

# Linked worktrees must never be treated as the shared checkout.
linked="$TMP_ROOT/restore-linked"
git -C "$repo" worktree add -q -b linked-restore "$linked" main
if out="$(cd "$linked" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration succeeded in a linked worktree"
fi
assert_contains "$out" "not a linked worktree"

# Create independent shared/remote pairs for restoration safety regressions.
init_restore_guard() {
  local name="$1"
  guard_remote="$TMP_ROOT/$name-remote.git"
  git init -q --bare -b main "$guard_remote"
  guard_repo="$(init_repo "$name")"
  git -C "$guard_repo" remote add origin "$guard_remote"
  git -C "$guard_repo" push -q origin main
  git -C "$guard_repo" switch -q -c old-task
  guard_upstream="$TMP_ROOT/$name-upstream"
  git clone -q "$guard_remote" "$guard_upstream"
  git -C "$guard_upstream" config user.name test
  git -C "$guard_upstream" config user.email test@example.invalid
}

# An LF-only edit to a CRLF checkout can be invisible after Git normalization.
init_restore_guard restore-normalized-content
git -C "$guard_repo" config core.autocrlf true
git -C "$guard_repo" switch -qc temporary-side
printf 'side\n' > "$guard_repo/base.txt"
git -C "$guard_repo" commit -qam side
git -C "$guard_repo" switch -q old-task
fixture_status="$(git -C "$guard_repo" status --porcelain)"
[[ -z "$fixture_status" ]] || fail "CRLF fixture is not clean: $fixture_status"
printf 'base\n' > "$guard_repo/base.txt"
git -C "$guard_repo" add base.txt
[[ -z "$(git -C "$guard_repo" status --porcelain)" ]] || fail "normalized edit is not hidden"
printf 'upstream\n' > "$guard_upstream/base.txt"
git -C "$guard_upstream" commit -qam upstream
git -C "$guard_upstream" push -q origin main
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted hidden normalized content"
fi
assert_contains "$out" "autocrlf"
[[ "$(cat "$guard_repo/base.txt")" == base ]] || fail "restoration lost normalized edit"
[[ "$(git -C "$guard_repo" branch --show-current)" == old-task ]] || fail "branch changed with normalized edit"

# Configured clean filters, including one literally named unspecified, require review.
for filter in example unspecified; do
  init_restore_guard "restore-clean-filter-$filter"
  printf 'base.txt filter=%s\n' "$filter" > "$guard_repo/.git/info/attributes"
  git -C "$guard_repo" config "filter.$filter.clean" cat
  if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
    fail "restoration accepted clean filter $filter"
  fi
  assert_contains "$out" "attributes"
  [[ "$(git -C "$guard_repo" branch --show-current)" == old-task ]] || fail "branch changed with clean filter"
done

# A same-size edit with preserved mtime must not be hidden by reduced stat checks.
init_restore_guard restore-stat-cache
touch -t 202001010000 "$guard_repo/base.txt"
git -C "$guard_repo" update-index --refresh
git -C "$guard_repo" config core.trustctime false
git -C "$guard_repo" config core.checkStat minimal
touch -r "$guard_repo/base.txt" "$TMP_ROOT/stat-reference"
printf 'user\n' > "$guard_repo/base.txt"
touch -r "$TMP_ROOT/stat-reference" "$guard_repo/base.txt"
[[ -z "$(git -C "$guard_repo" status --porcelain)" ]] || fail "stat-cache fixture is not hidden"
printf 'upstream\n' > "$guard_upstream/base.txt"
git -C "$guard_upstream" commit -qam upstream
git -C "$guard_upstream" push -q origin main
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted hidden same-size edit"
fi
assert_contains "$out" "checkout contains local or ignored state"
[[ "$(cat "$guard_repo/base.txt")" == user ]] || fail "restoration lost hidden edit"

# Git status does not enumerate untracked FIFOs.
init_restore_guard restore-special-file
mkfifo "$guard_repo/pipe"
[[ -z "$(git -C "$guard_repo" status --porcelain)" ]] || fail "FIFO fixture is not hidden"
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted FIFO"
fi
assert_contains "$out" "special filesystem"
[[ -p "$guard_repo/pipe" ]] || fail "restoration lost FIFO"

# Ambiguous short names must not prevent use of the actual remote-tracking ref.
init_restore_guard restore-ambiguous-remote
git -C "$guard_repo" branch origin/main
out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)" ||
  fail "restoration refused an ambiguous short remote name: $out"
assert_contains "$out" "restored main"

# A symbolic remote-tracking ref must not redirect an update to another ref.
init_restore_guard restore-symbolic-tracking
original_tracking="$(git -C "$guard_repo" rev-parse origin/main)"
git -C "$guard_repo" update-ref refs/recovery/previous "$original_tracking"
git -C "$guard_repo" symbolic-ref refs/remotes/origin/main refs/recovery/previous
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted symbolic remote-tracking ref"
fi
assert_contains "$out" "symbolic"
[[ "$(git -C "$guard_repo" symbolic-ref --no-recurse refs/remotes/origin/main)" == refs/recovery/previous ]] ||
  fail "symbolic tracking ref changed"
[[ "$(git -C "$guard_repo" branch --show-current)" == old-task ]] || fail "branch changed with symbolic tracking ref"

# Branch-specific merge options must not turn a fast-forward into a squash.
init_restore_guard restore-squash-config
git -C "$guard_repo" config branch.main.mergeOptions --squash
printf 'upstream\n' > "$guard_upstream/new.txt"
git -C "$guard_upstream" add new.txt
git -C "$guard_upstream" commit -qm upstream
git -C "$guard_upstream" push -q origin main
out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)" ||
  fail "restoration failed with squash configuration: $out"
assert_contains "$out" "restored main"
[[ "$(git -C "$guard_repo" rev-parse HEAD)" == "$(git -C "$guard_upstream" rev-parse HEAD)" ]] ||
  fail "squash configuration prevented fast-forward"

# A mode-only change must be preserved even if the repository ignores file modes.
init_restore_guard restore-filemode
git -C "$guard_repo" config core.fileMode false
chmod +x "$guard_repo/base.txt"
[[ -z "$(git -C "$guard_repo" status --porcelain)" ]] || fail "filemode fixture is not clean"
printf 'upstream\n' >> "$guard_upstream/base.txt"
git -C "$guard_upstream" commit -qam upstream
git -C "$guard_upstream" push -q origin main
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted a hidden executable-bit change"
fi
assert_contains "$out" "checkout contains local or ignored state"
[[ -x "$guard_repo/base.txt" ]] || fail "restoration lost executable-bit change"
[[ "$(git -C "$guard_repo" branch --show-current)" == old-task ]] || fail "branch changed with hidden file mode"

# An explicit object-ID fetch must not update configured recovery ref mappings.
init_restore_guard restore-refmap
original_recovery="$(git -C "$guard_repo" rev-parse HEAD)"
git -C "$guard_repo" update-ref refs/recovery/previous "$original_recovery"
printf 'upstream\n' > "$guard_upstream/new.txt"
git -C "$guard_upstream" add new.txt
git -C "$guard_upstream" commit -qm upstream
advertised_oid="$(git -C "$guard_upstream" rev-parse HEAD)"
git -C "$guard_upstream" push -q origin main
git -C "$guard_repo" config --add remote.origin.fetch "+$advertised_oid:refs/recovery/previous"
out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"
assert_contains "$out" "restored main"
[[ "$(git -C "$guard_repo" rev-parse refs/recovery/previous)" == "$original_recovery" ]] ||
  fail "fetch changed the configured recovery ref"

# Restoration must not launch automatic maintenance that could expire recovery history.
init_restore_guard restore-no-maintenance
printf 'upstream\n' > "$guard_upstream/new.txt"
git -C "$guard_upstream" add new.txt
git -C "$guard_upstream" commit -qm upstream
git -C "$guard_upstream" push -q origin main
trace="$TMP_ROOT/restore-maintenance.trace"
out="$(cd "$guard_repo" && GIT_TRACE="$trace" "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"
assert_contains "$out" "restored main"
if grep -q 'maintenance run --auto' "$trace"; then
  fail "restoration launched automatic maintenance"
fi

# Fetch must not prune or overwrite local tags when pruning is configured.
init_restore_guard restore-tag-pruning
git -C "$guard_repo" tag local-only
git -C "$guard_repo" tag shared-name
printf 'tagged upstream\n' > "$guard_upstream/tagged.txt"
git -C "$guard_upstream" add tagged.txt
git -C "$guard_upstream" commit -qm tagged
git -C "$guard_upstream" tag shared-name
git -C "$guard_upstream" push -q origin main refs/tags/shared-name
git -C "$guard_repo" config fetch.prune true
git -C "$guard_repo" config fetch.pruneTags true
tag_before="$(git -C "$guard_repo" rev-parse refs/tags/local-only)"
shared_tag_before="$(git -C "$guard_repo" rev-parse refs/tags/shared-name)"
out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"
assert_contains "$out" "restored main"
[[ "$(git -C "$guard_repo" rev-parse --verify refs/tags/local-only)" == "$tag_before" ]] ||
  fail "restoration pruned or changed a local tag"
[[ "$(git -C "$guard_repo" rev-parse --verify refs/tags/shared-name)" == "$shared_tag_before" ]] ||
  fail "restoration overwrote a local tag"

# Replacement refs and grafts can falsify ancestry and require manual review.
for kind in replacement graft; do
  init_restore_guard "restore-$kind"
  if [[ "$kind" == replacement ]]; then
    git -C "$guard_repo" commit -q --allow-empty -m other
    git -C "$guard_repo" replace HEAD^ HEAD
    git -C "$guard_repo" update-ref refs/heads/old-task HEAD^
  else
    mkdir -p "$guard_repo/.git/info"
    git -C "$guard_repo" rev-parse HEAD > "$guard_repo/.git/info/grafts"
  fi
  if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
    fail "restoration accepted $kind metadata"
  fi
  assert_contains "$out" "$kind"
  [[ "$(git -C "$guard_repo" branch --show-current)" == old-task ]] || fail "branch changed with $kind metadata"
done

# Git environment overrides must not redirect the index or checkout being inspected.
init_restore_guard restore-git-environment
alternate_index="$TMP_ROOT/alternate-index"
GIT_INDEX_FILE="$alternate_index" git -C "$guard_repo" read-tree HEAD
for variable in GIT_INDEX_FILE GIT_WORK_TREE GIT_CONFIG_COUNT; do
  case "$variable" in
    GIT_INDEX_FILE) value="$alternate_index" ;;
    GIT_WORK_TREE) value="$guard_repo" ;;
    GIT_CONFIG_COUNT) value=0 ;;
  esac
  if out="$(cd "$guard_repo" && env "$variable=$value" "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
    fail "restoration accepted $variable"
  fi
  assert_contains "$out" "$variable"
  [[ "$(git -C "$guard_repo" branch --show-current)" == old-task ]] || fail "branch changed with $variable"
done

# Hook-created checkout state after a fast-forward must not be reported as success.
init_restore_guard restore-post-merge
printf 'upstream\n' > "$guard_upstream/new.txt"
git -C "$guard_upstream" add new.txt
git -C "$guard_upstream" commit -qm upstream
git -C "$guard_upstream" push -q origin main
tracking_before="$(git -C "$guard_repo" rev-parse origin/main)"
hook_dir="$TMP_ROOT/restore-post-merge-hooks"
mkdir "$hook_dir"
cat > "$hook_dir/post-merge" <<'HOOK'
#!/usr/bin/env bash
printf 'hook work\n' > hook-output.txt
HOOK
chmod +x "$hook_dir/post-merge"
git -C "$guard_repo" config core.hooksPath "$hook_dir"
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration reported success despite post-merge hook changes"
fi
assert_contains "$out" "checkout contains local or ignored state"
[[ "$(cat "$guard_repo/hook-output.txt")" == "hook work" ]] || fail "hook output was lost"
[[ "$(git -C "$guard_repo" rev-parse origin/main)" == "$tracking_before" ]] || fail "tracking ref advanced after hook changed checkout"

# Git status can hide nested Git metadata inside an otherwise tracked directory.
for kind in directory file; do
  init_restore_guard "restore-nested-git-$kind"
  mkdir "$guard_upstream/nested"
  printf 'tracked\n' > "$guard_upstream/nested/tracked"
  git -C "$guard_upstream" add nested/tracked
  git -C "$guard_upstream" commit -qm 'add nested directory'
  git -C "$guard_upstream" push -q origin main
  git -C "$guard_repo" fetch -q origin main
  git -C "$guard_repo" merge -q --ff-only origin/main
  git -C "$guard_repo" update-ref -d ORIG_HEAD
  git -C "$guard_upstream" rm -q nested/tracked
  printf 'replacement\n' > "$guard_upstream/nested"
  git -C "$guard_upstream" add nested
  git -C "$guard_upstream" commit -qm 'replace nested directory'
  git -C "$guard_upstream" push -q origin main
  if [[ "$kind" == directory ]]; then
    mkdir "$guard_repo/nested/.git"
    printf 'preserve\n' > "$guard_repo/nested/.git/config"
    marker="$guard_repo/nested/.git/config"
  else
    printf 'gitdir: elsewhere\n' > "$guard_repo/nested/.git"
    marker="$guard_repo/nested/.git"
  fi
  [[ -z "$(git -C "$guard_repo" status --porcelain)" ]] || fail "nested Git fixture is not clean"
  if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
    fail "restoration accepted nested .git $kind"
  fi
  assert_contains "$out" "nested Git metadata"
  [[ -f "$marker" ]] || fail "restoration lost nested .git $kind"
  [[ "$(git -C "$guard_repo" branch --show-current)" == old-task ]] || fail "branch changed with nested Git metadata"
done

# Files created after the audit must not be overwritten by either checkout step.
wrapper_dir="$TMP_ROOT/git-wrapper"
mkdir -p "$wrapper_dir"
cat > "$wrapper_dir/git" <<'GIT'
#!/usr/bin/env bash
set -euo pipefail
action="${1:-}"
if [[ "$action" == -c && "${2:-}" == maintenance.auto=false && "${3:-}" == merge ]]; then
  action=merge
fi
if [[ "$action" == "$TEST_INJECT_AT" ]]; then
  mkdir -p "$(dirname "$TEST_INJECT_FILE")"
  printf 'concurrent user work\n' > "$TEST_INJECT_FILE"
fi
if [[ "${1:-}" == fetch && -n "${TEST_ADVANCE_REMOTE:-}" ]]; then
  "$TEST_REAL_GIT" "$@"
  "$TEST_REAL_GIT" --git-dir="$TEST_ADVANCE_REMOTE" update-ref refs/heads/main "$TEST_ADVANCE_OID"
  exit
fi
if [[ "$action" == "${TEST_ADVANCE_AT:-}" && -n "${TEST_ADVANCE_LATE_REMOTE:-}" ]]; then
  "$TEST_REAL_GIT" "$@"
  "$TEST_REAL_GIT" --git-dir="$TEST_ADVANCE_LATE_REMOTE" update-ref refs/heads/main "$TEST_ADVANCE_OID"
  exit
fi
if [[ "${1:-}" == symbolic-ref && "${2:-}" == --quiet && "${3:-}" == HEAD && -n "${TEST_BRANCH_COUNTER:-}" ]]; then
  count=0
  [[ ! -f "$TEST_BRANCH_COUNTER" ]] || count="$(cat "$TEST_BRANCH_COUNTER")"
  count=$((count + 1))
  printf '%s\n' "$count" > "$TEST_BRANCH_COUNTER"
  if [[ "$count" -eq 3 ]]; then
    "$TEST_REAL_GIT" switch -q alternate
  fi
fi
exec "$TEST_REAL_GIT" "$@"
GIT
chmod +x "$wrapper_dir/git"
real_git="$(type -P git)" || fail "cannot find Git executable"
for step in switch merge; do
  init_restore_guard "restore-race-$step"
  mkdir -p "$guard_upstream/cache"
  printf 'tracked upstream\n' > "$guard_upstream/cache/race.txt"
  git -C "$guard_upstream" add -f cache/race.txt
  git -C "$guard_upstream" commit -qm upstream
  git -C "$guard_upstream" push -q origin main
  if [[ "$step" == switch ]]; then
    git -C "$guard_repo" fetch -q origin main
    git -C "$guard_repo" update-ref refs/heads/main "$(git -C "$guard_upstream" rev-parse HEAD)"
  fi
  tracking_before="$(git -C "$guard_repo" rev-parse origin/main)"
  if out="$(cd "$guard_repo" && PATH="$wrapper_dir:$PATH" TEST_REAL_GIT="$real_git" \
      TEST_INJECT_AT="$step" TEST_INJECT_FILE="$guard_repo/cache/race.txt" \
      "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
    fail "restoration overwrote a concurrent ignored file during $step: $out"
  fi
  assert_contains "$out" "would be overwritten"
  [[ "$(cat "$guard_repo/cache/race.txt")" == "concurrent user work" ]] ||
    fail "restoration lost a concurrent ignored file during $step"
  [[ "$(git -C "$guard_repo" rev-parse origin/main)" == "$tracking_before" ]] ||
    fail "tracking ref advanced after failed $step"
done

# A remote advancing after fetch must be detected before or after fast-forward.
for step in switch merge; do
  init_restore_guard "restore-late-remote-$step"
  printf 'first\n' > "$guard_upstream/first.txt"
  git -C "$guard_upstream" add first.txt
  git -C "$guard_upstream" commit -qm first
  first_remote="$(git -C "$guard_upstream" rev-parse HEAD)"
  git -C "$guard_upstream" push -q origin main
  printf 'second\n' > "$guard_upstream/second.txt"
  git -C "$guard_upstream" add second.txt
  git -C "$guard_upstream" commit -qm second
  second_remote="$(git -C "$guard_upstream" rev-parse HEAD)"
  git -C "$guard_upstream" push -q origin main
  git --git-dir="$guard_remote" update-ref refs/heads/main "$first_remote"
  tracking_before="$(git -C "$guard_repo" rev-parse origin/main)"
  if out="$(cd "$guard_repo" && PATH="$wrapper_dir:$PATH" TEST_REAL_GIT="$real_git" \
      TEST_INJECT_AT=none TEST_INJECT_FILE="$guard_repo/unused" TEST_ADVANCE_AT="$step" \
      TEST_ADVANCE_LATE_REMOTE="$guard_remote" TEST_ADVANCE_OID="$second_remote" \
      "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
    fail "restoration accepted a remote that advanced during $step"
  fi
  assert_contains "$out" "remote default branch changed"
  if [[ "$step" == switch ]]; then
    [[ "$(git -C "$guard_repo" rev-parse HEAD)" == "$tracking_before" ]] || fail "stale remote tip was merged"
  else
    [[ "$(git -C "$guard_repo" rev-parse HEAD)" == "$first_remote" ]] || fail "partial fast-forward was not preserved"
  fi
  [[ "$(git -C "$guard_repo" rev-parse origin/main)" == "$tracking_before" ]] || fail "tracking ref advanced despite late remote change"
done

# A branch change detected before the merge must stop instead of advancing it.
init_restore_guard restore-branch-change
git -C "$guard_repo" branch alternate
original_alternate="$(git -C "$guard_repo" rev-parse alternate)"
printf 'upstream\n' > "$guard_upstream/new.txt"
git -C "$guard_upstream" add new.txt
git -C "$guard_upstream" commit -qm upstream
git -C "$guard_upstream" push -q origin main
if out="$(cd "$guard_repo" && PATH="$wrapper_dir:$PATH" TEST_REAL_GIT="$real_git" \
    TEST_INJECT_AT=none TEST_INJECT_FILE="$guard_repo/unused" \
    TEST_BRANCH_COUNTER="$TMP_ROOT/branch-check-count" \
    "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted a changed current branch"
fi
assert_contains "$out" "changed during restoration"
[[ "$(git -C "$guard_repo" rev-parse alternate)" == "$original_alternate" ]] ||
  fail "restoration advanced the unexpected branch"

# A rewound remote must not destroy the last-known remote-tracking ref.
init_restore_guard restore-rewind
old_remote="$(git -C "$guard_repo" rev-parse HEAD)"
printf 'new remote work\n' > "$guard_upstream/new.txt"
git -C "$guard_upstream" add new.txt
git -C "$guard_upstream" commit -qm upstream
git -C "$guard_upstream" push -q origin main
git -C "$guard_repo" fetch -q origin main
tracking_before="$(git -C "$guard_repo" rev-parse origin/main)"
printf 'existing fetch metadata\n' > "$guard_repo/.git/FETCH_HEAD"
git --git-dir="$guard_remote" update-ref refs/heads/main "$old_remote"
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted a rewound remote"
fi
assert_contains "$out" "remote default branch"
[[ "$(git -C "$guard_repo" rev-parse origin/main)" == "$tracking_before" ]] ||
  fail "restoration rewound the remote-tracking ref"
[[ "$(cat "$guard_repo/.git/FETCH_HEAD")" == "existing fetch metadata" ]] ||
  fail "restoration overwrote existing fetch metadata"

# A remote that changes during fetch must not be mistaken for the current default.
init_restore_guard restore-moving-remote
printf 'first\n' > "$guard_upstream/first.txt"
git -C "$guard_upstream" add first.txt
git -C "$guard_upstream" commit -qm first
first_remote="$(git -C "$guard_upstream" rev-parse HEAD)"
printf 'second\n' > "$guard_upstream/second.txt"
git -C "$guard_upstream" add second.txt
git -C "$guard_upstream" commit -qm second
second_remote="$(git -C "$guard_upstream" rev-parse HEAD)"
git -C "$guard_upstream" push -q origin main
git --git-dir="$guard_remote" update-ref refs/heads/main "$first_remote"
if out="$(cd "$guard_repo" && PATH="$wrapper_dir:$PATH" TEST_REAL_GIT="$real_git" \
    TEST_INJECT_AT=none TEST_INJECT_FILE="$guard_repo/unused" \
    TEST_ADVANCE_REMOTE="$guard_remote" TEST_ADVANCE_OID="$second_remote" \
    "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted a default branch that moved during fetch"
fi
assert_contains "$out" "remote default branch changed"
[[ "$(git -C "$guard_repo" branch --show-current)" == old-task ]] ||
  fail "branch changed after the remote moved"

# Incoming gitlinks require manual review even if the current index has none.
init_restore_guard restore-incoming-submodule
git -C "$guard_upstream" update-index --add --cacheinfo "160000,$(git -C "$guard_upstream" rev-parse HEAD),nested"
git -C "$guard_upstream" commit -qm 'add gitlink'
git -C "$guard_upstream" push -q origin main
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted an incoming submodule"
fi
assert_contains "$out" "submodules require manual review"
[[ "$(git -C "$guard_repo" branch --show-current)" == old-task ]] ||
  fail "branch changed before incoming submodule review"

# The local default can contain a gitlink even if the fetched tip removed it.
init_restore_guard restore-local-submodule
git -C "$guard_upstream" update-index --add --cacheinfo "160000,$(git -C "$guard_upstream" rev-parse HEAD),nested"
git -C "$guard_upstream" commit -qm 'add gitlink'
local_gitlink="$(git -C "$guard_upstream" rev-parse HEAD)"
git -C "$guard_upstream" update-index --force-remove nested
git -C "$guard_upstream" commit -qm 'remove gitlink'
git -C "$guard_upstream" push -q origin main
git -C "$guard_repo" fetch -q origin main
git -C "$guard_repo" update-ref refs/heads/main "$local_gitlink"
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted a submodule in the local default branch"
fi
assert_contains "$out" "submodules require manual review"
[[ "$(git -C "$guard_repo" branch --show-current)" == old-task ]] ||
  fail "branch changed before local-default submodule review"

# Existing recovery refs may contain the only reference to earlier work.
init_restore_guard restore-orig-head
printf 'upstream\n' > "$guard_upstream/new.txt"
git -C "$guard_upstream" add new.txt
git -C "$guard_upstream" commit -qm upstream
git -C "$guard_upstream" push -q origin main
git -C "$guard_repo" fetch -q origin main
orig_head="$(git -C "$guard_repo" rev-parse origin/main)"
git -C "$guard_repo" update-ref ORIG_HEAD "$orig_head"
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted an existing ORIG_HEAD"
fi
assert_contains "$out" "ORIG_HEAD"
[[ "$(git -C "$guard_repo" rev-parse ORIG_HEAD)" == "$orig_head" ]] ||
  fail "restoration overwrote ORIG_HEAD"

# Recovery refs can be stored in reftable without a loose .git/ORIG_HEAD file.
table_repo="$TMP_ROOT/restore-reftable"
if git init -q -b main --ref-format=reftable "$table_repo" 2>/dev/null; then
  table_remote="$TMP_ROOT/restore-reftable-remote.git"
  git init -q --bare -b main "$table_remote"
  git -C "$table_repo" config user.name test
  git -C "$table_repo" config user.email test@example.invalid
  git -C "$table_repo" commit -q --allow-empty -m base
  git -C "$table_repo" remote add origin "$table_remote"
  git -C "$table_repo" push -q origin main
  git -C "$table_repo" update-ref refs/remotes/origin/main HEAD
  git -C "$table_repo" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
  git -C "$table_repo" switch -q -c old-task
  git -C "$table_repo" update-ref ORIG_HEAD HEAD
  [[ ! -e "$table_repo/.git/ORIG_HEAD" ]] || fail "reftable fixture has a loose ORIG_HEAD"
  if out="$(cd "$table_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
    fail "restoration accepted reftable ORIG_HEAD"
  fi
  assert_contains "$out" "ORIG_HEAD"
  git -C "$table_repo" rev-parse --verify ORIG_HEAD >/dev/null || fail "reftable ORIG_HEAD was lost"
  git -C "$table_repo" update-ref -d ORIG_HEAD
  git -C "$table_repo" update-ref MERGE_AUTOSTASH HEAD
  [[ ! -e "$table_repo/.git/MERGE_AUTOSTASH" ]] || fail "reftable fixture has a loose MERGE_AUTOSTASH"
  if out="$(cd "$table_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
    fail "restoration accepted reftable MERGE_AUTOSTASH"
  fi
  assert_contains "$out" "MERGE_AUTOSTASH"
  git -C "$table_repo" rev-parse --verify MERGE_AUTOSTASH >/dev/null || fail "reftable MERGE_AUTOSTASH was lost"
else
  printf 'skip: Git does not support reftable fixtures\n' >&2
fi

# Resolved conflict metadata can exist in an otherwise clean index.
init_restore_guard restore-resolve-undo
git -C "$guard_repo" switch -qc conflict-side
printf 'side\n' > "$guard_repo/base.txt"
git -C "$guard_repo" commit -qam side
git -C "$guard_repo" switch -q old-task
printf 'local\n' > "$guard_repo/base.txt"
git -C "$guard_repo" commit -qam local
if git -C "$guard_repo" merge -q conflict-side >/dev/null 2>&1; then
  fail "resolve-undo fixture did not conflict"
fi
printf 'resolved\n' > "$guard_repo/base.txt"
git -C "$guard_repo" add base.txt
git -C "$guard_repo" commit -qm resolved
git -C "$guard_repo" update-ref -d ORIG_HEAD
[[ -z "$(git -C "$guard_repo" status --porcelain)" ]] || fail "resolve-undo fixture is not clean"
undo_before="$(git -C "$guard_repo" ls-files --resolve-undo)"
[[ -n "$undo_before" ]] || fail "resolve-undo fixture has no conflict metadata"
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted resolve-undo metadata"
fi
assert_contains "$out" "resolve-undo"
[[ "$(git -C "$guard_repo" ls-files --resolve-undo)" == "$undo_before" ]] ||
  fail "restoration lost resolve-undo metadata"

# A clean porcelain status does not mean a merge has been completed.
init_restore_guard restore-in-progress-merge
git -C "$guard_repo" switch -qc pending-merge
git -C "$guard_repo" commit -q --allow-empty -m pending
git -C "$guard_repo" switch -q old-task
git -C "$guard_repo" merge -q --no-ff --no-commit pending-merge
git -C "$guard_repo" update-ref -d ORIG_HEAD
[[ -z "$(git -C "$guard_repo" status --porcelain)" ]] || fail "merge fixture is not clean"
merge_head="$(cat "$guard_repo/.git/MERGE_HEAD")"
if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
  fail "restoration accepted an in-progress merge"
fi
assert_contains "$out" "MERGE_HEAD"
[[ "$(cat "$guard_repo/.git/MERGE_HEAD")" == "$merge_head" ]] ||
  fail "restoration lost in-progress merge state"

for state in rebase-merge sequencer; do
  init_restore_guard "restore-in-progress-$state"
  mkdir "$guard_repo/.git/$state"
  if out="$(cd "$guard_repo" && "$RESTORE" --confirm-extracted --confirm-restoration --confirm-quiescent 2>&1)"; then
    fail "restoration accepted in-progress $state"
  fi
  assert_contains "$out" "$state"
  [[ -d "$guard_repo/.git/$state" ]] || fail "restoration lost in-progress $state"
done

printf 'ok\n'
