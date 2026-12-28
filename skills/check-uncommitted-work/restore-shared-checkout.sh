#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf '[restore-shared-checkout] error: %s\n' "$*" >&2
  exit 1
}

[[ $# -eq 3 && "$1" == --confirm-extracted && "$2" == --confirm-restoration && "$3" == --confirm-quiescent ]] ||
  fail "requires confirmation: --confirm-extracted --confirm-restoration --confirm-quiescent"

local_git_env="$(git rev-parse --local-env-vars)" || fail "cannot inspect Git environment"
exported_names="$(compgen -e)" || fail "cannot inspect exported environment"
while IFS= read -r name; do
  if grep -Fxq "$name" <<< "$exported_names"; then
    fail "$name is set; run without Git repository-state overrides"
  fi
done <<< "$local_git_env"

repo_root="$(git rev-parse --show-toplevel 2>/dev/null)" || fail "not inside a git repository"
cd "$repo_root"
git_dir="$(cd "$(git rev-parse --git-dir)" && pwd -P)" || fail "cannot resolve git directory"
common_dir="$(cd "$(git rev-parse --git-common-dir)" && pwd -P)" || fail "cannot resolve common git directory"
[[ "$git_dir" == "$common_dir" ]] || fail "run from the shared checkout, not a linked worktree"
initial_ref="$(git symbolic-ref --quiet HEAD)" || fail "detached HEAD requires manual review"
initial_head="$(git rev-parse --verify HEAD)" || fail "cannot inspect current HEAD"

check_tracked_contents() (
  local temp_dir index_status autocrlf config_status path attribute value
  if autocrlf="$(git config --get core.autocrlf)"; then
    autocrlf="$(printf '%s' "$autocrlf" | tr '[:upper:]' '[:lower:]')"
    case "$autocrlf" in
      false|no|off|0) ;;
      *) fail "core.autocrlf requires manual review before restoration" ;;
    esac
  else
    config_status=$?
    [[ "$config_status" -eq 1 ]] || fail "cannot inspect core.autocrlf"
  fi
  temp_dir="$(mktemp -d "$git_dir/restore-check.XXXXXXXX")" || fail "cannot create temporary index directory"
  trap 'rm -f -- "$temp_dir/index" "$temp_dir/index.lock" "$temp_dir/paths" "$temp_dir/attributes"; rmdir -- "$temp_dir"' EXIT
  GIT_INDEX_FILE="$temp_dir/index" git -c core.splitIndex=false -c core.ignoreStat=false read-tree HEAD ||
    fail "cannot create temporary index"
  GIT_INDEX_FILE="$temp_dir/index" git ls-files -z > "$temp_dir/paths" ||
    fail "cannot inspect tracked paths"
  git check-attr -z --stdin --all < "$temp_dir/paths" > "$temp_dir/attributes" ||
    fail "cannot inspect tracked file attributes"
  while IFS= read -r -d '' path && IFS= read -r -d '' attribute && IFS= read -r -d '' value; do
    case "$attribute" in
      text|eol|filter|ident|working-tree-encoding)
        fail "tracked file attributes require manual review before restoration ($attribute=$value on $path)" ;;
    esac
  done < "$temp_dir/attributes"
  if GIT_INDEX_FILE="$temp_dir/index" git -c core.splitIndex=false -c core.ignoreStat=false -c core.fsmonitor=false \
      -c core.fileMode=true -c core.trustctime=true -c core.checkStat=default update-index --refresh >/dev/null; then
    :
  else
    index_status=$?
    [[ "$index_status" -eq 1 ]] || fail "cannot inspect tracked file contents"
    fail "checkout contains local or ignored state; preserve and remove it from the checkout before restoration"
  fi
)

check_checkout() {
  local name path ref_status replacement_refs index_flags resolve_undo status nested_git special_files empty_dirs submodules
  replacement_refs="$(git for-each-ref --format='%(refname)' refs/replace/)" ||
    fail "cannot inspect replacement refs"
  [[ -z "$replacement_refs" ]] || fail "replacement refs require manual review before restoration"
  path="$(git rev-parse --git-path info/grafts)" || fail "cannot inspect graft metadata"
  [[ ! -e "$path" && ! -L "$path" ]] || fail "graft metadata requires manual review before restoration"
  for name in ORIG_HEAD MERGE_HEAD MERGE_MSG MERGE_MODE MERGE_AUTOSTASH AUTO_MERGE \
    CHERRY_PICK_HEAD REVERT_HEAD REBASE_HEAD rebase-apply rebase-merge sequencer \
    BISECT_LOG BISECT_START BISECT_NAMES BISECT_TERMS BISECT_EXPECTED_REV SQUASH_MSG; do
    [[ "${1:-}" != after-merge || "$name" != ORIG_HEAD ]] || continue
    path="$(git rev-parse --git-path "$name")" || fail "cannot inspect Git state $name"
    [[ ! -e "$path" && ! -L "$path" ]] || fail "Git state $name exists; preserve and review it before restoration"
  done
  for name in ORIG_HEAD MERGE_HEAD MERGE_AUTOSTASH AUTO_MERGE CHERRY_PICK_HEAD REVERT_HEAD REBASE_HEAD; do
    [[ "${1:-}" != after-merge || "$name" != ORIG_HEAD ]] || continue
    if git show-ref --verify --quiet "$name"; then
      fail "Git state $name exists; preserve and review it before restoration"
    else
      ref_status=$?
      [[ "$ref_status" -eq 1 ]] || fail "cannot inspect Git ref $name"
    fi
  done
  index_flags="$(git ls-files -v)" || fail "cannot inspect index flags"
  if grep -q '^[a-zS] ' <<< "$index_flags"; then
    fail "index flags can hide local changes; review assume-unchanged or skip-worktree paths"
  fi
  resolve_undo="$(git ls-files --resolve-undo)" || fail "cannot inspect resolve-undo metadata"
  [[ -z "$resolve_undo" ]] || fail "resolve-undo metadata requires manual review before restoration"
  status="$(git -c core.fsmonitor=false -c core.fileMode=true -c core.trustctime=true -c core.checkStat=default \
    status --porcelain=v1 --untracked-files=all --ignored=matching --ignore-submodules=none)" ||
    fail "cannot inspect checkout state"
  [[ -z "$status" ]] || fail "checkout contains local or ignored state; preserve and remove it from the checkout before restoration"
  nested_git="$(find . -path './.git' -prune -o -iname .git -print -prune)" ||
    fail "cannot inspect nested Git metadata"
  [[ -z "$nested_git" ]] || fail "nested Git metadata requires manual review before restoration"
  special_files="$(find . -path './.git' -prune -o ! -type f ! -type d ! -type l -print)" ||
    fail "cannot inspect special filesystem entries"
  [[ -z "$special_files" ]] || fail "special filesystem entries require manual review before restoration"
  empty_dirs="$(find . -name .git -prune -o -type d -empty -print)" ||
    fail "cannot inspect checkout directories"
  [[ -z "$empty_dirs" ]] || fail "checkout contains empty directories, which Git cannot preserve; review them before restoration"
  submodules="$(git ls-files --stage)" || fail "cannot inspect index"
  if grep -q '^160000 ' <<< "$submodules"; then
    fail "submodules require manual review before restoration"
  fi
  check_tracked_contents
}

check_checkout

remote_head="$(git symbolic-ref --quiet --no-recurse refs/remotes/origin/HEAD)" ||
  fail "origin/HEAD is not set; determine the default branch before restoration"
[[ "$remote_head" == refs/remotes/origin/* && "$remote_head" != refs/remotes/origin/HEAD ]] ||
  fail "origin/HEAD does not point directly to a remote-tracking branch"
default_branch="${remote_head#refs/remotes/origin/}"
default_ref="$remote_head"
local_ref="refs/heads/$default_branch"
git show-ref --verify --quiet "$local_ref" || fail "local default branch $default_branch does not exist"
if git symbolic-ref --quiet --no-recurse "$default_ref" >/dev/null; then
  fail "symbolic remote-tracking ref requires manual review"
else
  ref_status=$?
  [[ "$ref_status" -eq 1 ]] || fail "cannot inspect remote-tracking ref"
fi
tracking_head="$(git rev-parse --verify "$default_ref^{commit}")" || fail "origin/$default_branch is missing"
remote_info="$(git ls-remote --symref origin HEAD)" || fail "cannot query remote default branch"
remote_default="$(awk '$1 == "ref:" && $3 == "HEAD" { print $2 }' <<< "$remote_info")"
[[ "$remote_default" == "refs/heads/$default_branch" ]] ||
  fail "remote default branch is unavailable or differs from origin/HEAD; review and update origin/HEAD"
remote_head_oid="$(awk '$2 == "HEAD" && $1 != "ref:" { print $1 }' <<< "$remote_info")"
[[ "$remote_head_oid" =~ ^([0-9a-f]{40}|[0-9a-f]{64})$ ]] || fail "remote default branch has an invalid commit ID"
git fetch --refmap= --no-tags --no-prune --no-prune-tags --no-auto-maintenance --no-write-fetch-head --no-recurse-submodules origin "$remote_head_oid" ||
  fail "cannot fetch the advertised default-branch commit"
remote_after_fetch="$(git ls-remote --symref origin HEAD)" || fail "cannot recheck remote default branch"
[[ "$remote_after_fetch" == "$remote_info" ]] ||
  fail "remote default branch changed during fetch; review and retry"
git merge-base --is-ancestor "$tracking_head" "$remote_head_oid" ||
  fail "remote default branch was rewritten; its existing tracking ref was preserved"
git merge-base --is-ancestor HEAD "$remote_head_oid" ||
  fail "current HEAD is not an ancestor of origin/$default_branch; review committed work manually"
git merge-base --is-ancestor "$local_ref" "$remote_head_oid" ||
  fail "local $default_branch has commits not in origin/$default_branch; review manually"
local_head="$(git rev-parse --verify "$local_ref^{commit}")" || fail "cannot inspect local $default_branch"

for tree in "$local_ref" "$remote_head_oid"; do
  tree_entries="$(git ls-tree -r --full-tree "$tree")" || fail "cannot inspect destination tree"
  if grep -q '^160000 ' <<< "$tree_entries"; then
    fail "submodules require manual review before restoration"
  fi
done

check_checkout
[[ "$(git symbolic-ref --quiet HEAD)" == "$initial_ref" && "$(git rev-parse HEAD)" == "$initial_head" ]] ||
  fail "current branch changed during restoration; review it manually"
git switch --no-overwrite-ignore "$default_branch" || fail "cannot switch to $default_branch"
check_checkout
[[ "$(git symbolic-ref --quiet HEAD)" == "$local_ref" && "$(git rev-parse HEAD)" == "$local_head" ]] ||
  fail "$default_branch changed during restoration; review it manually"
remote_before_merge="$(git ls-remote --symref origin HEAD)" || fail "cannot recheck remote default branch"
[[ "$remote_before_merge" == "$remote_info" ]] || fail "remote default branch changed before fast-forward; review and retry"
git -c maintenance.auto=false merge --no-squash --no-autostash --ff-only --no-overwrite-ignore "$remote_head_oid" ||
  fail "cannot fast-forward $default_branch"
[[ "$(git symbolic-ref --quiet HEAD)" == "$local_ref" && "$(git rev-parse HEAD)" == "$remote_head_oid" ]] ||
  fail "$default_branch changed during restoration; review the checkout manually"
check_checkout after-merge
remote_after_merge="$(git ls-remote --symref origin HEAD)" || fail "cannot recheck remote default branch"
[[ "$remote_after_merge" == "$remote_info" ]] || fail "remote default branch changed after fast-forward; review and retry"
git update-ref --no-deref "$default_ref" "$remote_head_oid" "$tracking_head" ||
  fail "origin/$default_branch changed during restoration; review it manually"
printf 'restored %s to origin/%s\n' "$default_branch" "$default_branch"
