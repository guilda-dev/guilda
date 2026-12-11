#!/usr/bin/env bash
# Release versionX.Y into main without the coding-assistant config.
#
# Usage (from a clean checkout of the development branch, which carries this
# script; versionX.Y itself has no .claude/), in Bash on macOS/Linux or
# Git Bash on Windows:
#   bash .claude/release/release.sh X.Y -F <message file>
#
# Switches to main, merges versionX.Y with --no-ff, and makes the merge result
# exactly the tree of versionX.Y: changes that exist only on main (an older
# line of development) give way to the release, so they cannot conflict.
# The excluded paths (INTEGRATION_EXCLUDE in common.sh; integrate.sh already
# keeps them out of versionX.Y) are removed again as a safeguard. Commits with
# the message file (a subject and a body that summarise the release; it must
# not name the coding assistants), tags vX.Y, and checks that main has none of those paths and no submodule of
# a private repository (PRIVATE_SUBMODULE_URLS in common.sh).
# Nothing is pushed: the push command is printed at the end.
# Rules: _GUILDAdoc/developer/git-workflow.html#release
set -u
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
run_from_copy "$@"

[ $# -eq 3 ] && [ "$2" = -F ] || die "usage: bash .claude/release/release.sh X.Y -F <message file>"
version=$1
[ -f "$3" ] || die "no message file $3"
message=$(git stripspace <"$3") || die "cannot read $3"
[ -n "$(printf '%s\n' "$message" | head -n 1)" ] || die "the message file has no subject line"
[ "$(printf '%s\n' "$message" | sed -n '3,$p' | grep -c .)" -gt 0 ] || die "the message has no body; summarise the release"
printf '%s\n' "$message" | grep -q -i -E 'claude|codex|copilot|anthropic' &&
  die "the message mentions a coding assistant; the message is public, reword it"
check_version "$version"
branch=version$version
tag=v$version

go_to_repo_root
orig=$(git symbolic-ref --short -q HEAD) || die "HEAD is detached; switch to the development branch first"
[ "$orig" != main ] || die "run this from the development branch, not main"
has_ref "refs/heads/$branch" || die "no local branch $branch"
require_clean
ensure_main
! has_ref "refs/tags/$tag" || die "tag $tag already exists"

# Undo the merge and go back to the starting branch before failing.
abort() {
  git merge --abort 2>/dev/null
  git switch -q "$orig"
  die "$*"
}

git switch -q main || die "cannot switch to main"
if ! git merge --no-ff --no-commit "$branch"; then
  echo "merge stopped on conflicts; the result is taken from $branch"
fi
has_ref "MERGE_HEAD" || abort "the merge did not start (nothing new in $branch, or see the git message above)"
# The release is versionX.Y: index and working tree become its tree, which
# also settles conflicts with changes made only on main.
git read-tree --reset -u "$branch" || abort "cannot take the tree of $branch"
# -f: the merged paths are staged; ignored local files (.claude/worktrees/) are untouched.
git rm -r -q -f --ignore-unmatch -- "${INTEGRATION_EXCLUDE[@]}" >/dev/null ||
  abort "cannot remove the excluded paths from the merge result"

conflicts=$(git diff --name-only --diff-filter=U)
[ -z "$conflicts" ] || abort "merge conflicts in:
$conflicts
Resolve them on $DEV_BRANCH, integrate again (integrate.sh), and run this script again."

printf '%s\n' "$message" | git commit -q -F - || die "commit failed; the merge is still in progress (git merge --abort to undo)"
git tag -a "$tag" -m "GUILDA $tag" || die "tagging failed"

[ "$(git rev-parse "main^{tree}")" = "$(git rev-parse "$branch^{tree}")" ] ||
  die "the release commit on main differs from $branch"
left=$(git ls-tree -r --name-only main -- "${INTEGRATION_EXCLUDE[@]}")
[ -z "$left" ] || die "main still contains excluded files:
$left"
left=$(private_submodules main)
[ -z "$left" ] || die "main has a submodule of a private repository:
$left"

git switch -q "$orig" || die "released, but cannot switch back to $orig"
echo "Released $tag on main ($(git rev-parse --short main)); excluded paths absent: ${INTEGRATION_EXCLUDE[*]}; no private submodule"
echo "Review, then push with:"
echo "  git push origin main $tag"
echo "Then create the next snapshot branch from main:"
echo "  bash .claude/release/start-version.sh <next X.Y>"
