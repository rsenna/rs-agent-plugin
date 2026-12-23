#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf '[restore-shared-checkout] error: %s\n' "$*" >&2
  exit 1
}

[[ $# -eq 2 && "$1" == --confirm-extracted && "$2" == --confirm-restoration ]] ||
  fail "requires confirmation: --confirm-extracted --confirm-restoration"

repo_root="$(git rev-parse --show-toplevel 2>/dev/null)" || fail "not inside a git repository"
cd "$repo_root"
git_dir="$(cd "$(git rev-parse --git-dir)" && pwd -P)" || fail "cannot resolve git directory"
common_dir="$(cd "$(git rev-parse --git-common-dir)" && pwd -P)" || fail "cannot resolve common git directory"
[[ "$git_dir" == "$common_dir" ]] || fail "run from the shared checkout, not a linked worktree"
[[ -n "$(git branch --show-current)" ]] || fail "detached HEAD requires manual review"

index_flags="$(git ls-files -v)" || fail "cannot inspect index flags"
if grep -q '^[a-zS] ' <<< "$index_flags"; then
  fail "index flags can hide local changes; review assume-unchanged or skip-worktree paths"
fi
status="$(git -c core.fsmonitor=false status --porcelain=v1 --untracked-files=all --ignored=matching --ignore-submodules=none)" ||
  fail "cannot inspect checkout state"
[[ -z "$status" ]] || fail "checkout contains local or ignored state; preserve and remove it from the checkout before restoration"
empty_dirs="$(find . -name .git -prune -o -type d -empty -print)" ||
  fail "cannot inspect checkout directories"
[[ -z "$empty_dirs" ]] || fail "checkout contains empty directories, which Git cannot preserve; review them before restoration"
submodules="$(git ls-files --stage)" || fail "cannot inspect index"
if grep -q '^160000 ' <<< "$submodules"; then
  fail "submodules require manual review before restoration"
fi

remote_head="$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD)" ||
  fail "origin/HEAD is not set; determine the default branch before restoration"
default_branch="${remote_head#origin/}"
default_ref="refs/remotes/origin/$default_branch"
local_ref="refs/heads/$default_branch"
git show-ref --verify --quiet "$local_ref" || fail "local default branch $default_branch does not exist"
remote_info="$(git ls-remote --symref origin HEAD)" || fail "cannot query remote default branch"
remote_default="$(awk '$1 == "ref:" && $3 == "HEAD" { print $2 }' <<< "$remote_info")"
[[ "$remote_default" == "refs/heads/$default_branch" ]] ||
  fail "remote default branch is unavailable or differs from origin/HEAD; review and update origin/HEAD"
git fetch --no-tags origin "+refs/heads/$default_branch:$default_ref" || fail "cannot fetch origin/$default_branch"
git merge-base --is-ancestor HEAD "$default_ref" ||
  fail "current HEAD is not an ancestor of origin/$default_branch; review committed work manually"
git merge-base --is-ancestor "$local_ref" "$default_ref" ||
  fail "local $default_branch has commits not in origin/$default_branch; review manually"

git switch "$default_branch" || fail "cannot switch to $default_branch"
git merge --ff-only "$default_ref" || fail "cannot fast-forward $default_branch"
printf 'restored %s to origin/%s\n' "$default_branch" "$default_branch"
