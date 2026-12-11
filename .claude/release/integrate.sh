#!/usr/bin/env bash
# Snapshot the development branch into versionX.Y without the assistant config.
#
# Usage (from any checkout of the repository, in Bash on macOS/Linux or
# Git Bash on Windows):
#   bash .claude/release/integrate.sh X.Y --log       # list what is new
#   bash .claude/release/integrate.sh X.Y -F <file>   # make the snapshot
#   bash .claude/release/integrate.sh X.Y -F <file> --source <commit>
#
# --log prints the first-parent log of DEV_BRANCH (common.sh) since the last
# integration into versionX.Y, to draft the message from. It changes nothing.
#
# -F makes one commit on top of versionX.Y whose tree is the tip of DEV_BRANCH
# minus INTEGRATION_EXCLUDE (common.sh) and minus the dev-only blocks below.
# The message is the file: a subject line, a blank line, and a body that
# summarises what this integration adds or changes. The script appends the
# trailer "Source: <DEV_BRANCH>@<full sha>", which the next run reads to find
# the last integrated commit. The development history is not brought in: the
# commit's only parent is the previous versionX.Y tip.
# The branch ref is moved by fast-forward with git plumbing, so no checkout,
# branch switch or working-tree change is needed. Nothing is pushed: the push
# command is printed at the end. If the new tree still has an excluded path,
# a submodule of a private repository (PRIVATE_SUBMODULE_URLS in common.sh),
# or a match of ASSISTANT_NAMES in the tree or the message, the branch is not
# moved.
#
# --source snapshots <commit> instead of the tip of DEV_BRANCH, to release
# only part of the development: cut a work branch from the last integrated
# commit (the Source trailer), cherry-pick the merges to release onto it, and
# pass that branch. The Source trailer then names <commit>.
# Rules: _GUILDAdoc/developer/git-workflow.html#integration
set -u
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

usage="usage: bash .claude/release/integrate.sh X.Y --log
       bash .claude/release/integrate.sh X.Y -F <message file> [--source <commit>]"
[ $# -ge 2 ] || die "$usage"
version=$1
mode=
msg_file=
source_rev=
case $2 in
  --log) [ $# -eq 2 ] || die "$usage"; mode=log ;;
  -F) mode=commit; msg_file=${3:-}
      [ $# -eq 3 ] || { [ $# -eq 5 ] && [ "$4" = --source ]; } || die "$usage"
      source_rev=${5:-} ;;
  *) die "$usage" ;;
esac
check_version "$version"
branch=version$version

# Lines that open and close a dev-only block. The block stays in the
# development files but is cut out of every snapshot, marker lines included:
#   # >>> dev-only ...      ...  # <<< dev-only ...     (.gitignore and similar)
#   <!-- dev-only:start --> ...  <!-- dev-only:end -->   (HTML)
DEV_ONLY_START='^[[:space:]]*(# >>> dev-only|<!-- dev-only:start)([[:space:]].*)?$'
DEV_ONLY_END='^[[:space:]]*(# <<< dev-only|<!-- dev-only:end)([[:space:]].*)?$'
# Names that must not appear anywhere in a snapshot (case-insensitive).
ASSISTANT_NAMES='claude|codex|copilot|anthropic'

# Copy stdin to stdout without the dev-only blocks; fail on unmatched markers.
# $1 is the file name for the error messages.
strip_dev_only() {
  awk -v s="$DEV_ONLY_START" -v e="$DEV_ONLY_END" -v f="$1" '
    $0 ~ s { if (inside) { print f ":" NR ": dev-only start inside a block" > "/dev/stderr"; bad = 1; exit 1 }
             inside = 1; next }
    $0 ~ e { if (!inside) { print f ":" NR ": dev-only end without a start" > "/dev/stderr"; bad = 1; exit 1 }
             inside = 0; next }
    !inside { print }
    END { if (!bad && inside) { print f ": dev-only block not closed" > "/dev/stderr"; exit 1 } }'
}

if [ "$mode" = commit ]; then
  [ -f "$msg_file" ] || die "no message file $msg_file"
  message=$(git stripspace <"$msg_file") || die "cannot read $msg_file"
fi

go_to_repo_root
has_ref "refs/heads/$DEV_BRANCH" || die "no local branch $DEV_BRANCH"
has_ref "refs/heads/$branch" || die "no local branch $branch (create it from origin: git branch --track $branch origin/$branch)"
if has_ref "refs/remotes/origin/$branch" && ! git merge-base --is-ancestor "origin/$branch" "$branch"; then
  die "local $branch is behind origin/$branch; update it first (git fetch origin $branch:$branch)"
fi
# update-ref would leave a worktree that has the branch checked out out of sync.
if git worktree list --porcelain | grep -qx "branch refs/heads/$branch"; then
  die "$branch is checked out in a worktree (git worktree list); switch that worktree to another branch first"
fi

if [ -n "$source_rev" ]; then
  dev=$(git rev-parse -q --verify "$source_rev^{commit}") || die "no commit $source_rev"
else
  dev=$(git rev-parse "refs/heads/$DEV_BRANCH^{commit}")
fi
dev_short=$(git rev-parse --short "$dev")
old=$(git rev-parse "refs/heads/$branch^{commit}")

# The last integrated development commit: the Source trailer, or the sha in
# the subject of the older "chore: integrate <branch> (<sha>)" snapshots.
last_dev=
src=$(git log -1 --format=%B "$old" | sed -n 's/^Source: [^@]*@\([0-9a-f]\{7,\}\)$/\1/p' | tail -n 1)
if [ -n "$src" ]; then
  last_dev=$(git rev-parse -q --verify "$src^{commit}")
elif [[ $(git log -1 --format=%s "$old") =~ ^chore:\ integrate\ .+\ \(([0-9a-f]+)\)$ ]]; then
  last_dev=$(git rev-parse -q --verify "${BASH_REMATCH[1]}^{commit}")
fi
[ "$last_dev" != "$dev" ] || die "$DEV_BRANCH ($dev_short) is unchanged since the last integration into $branch"

if [ "$mode" = log ]; then
  if [ -n "$last_dev" ]; then
    echo "$DEV_BRANCH since the last integration into $branch ($(git rev-parse --short "$last_dev")..$dev_short):"
    git log --first-parent --oneline "$last_dev..$dev"
  else
    echo "No earlier integration found on $branch; last 50 first-parent commits of $DEV_BRANCH:"
    git log --first-parent --oneline -50 "$dev"
  fi
  exit 0
fi

subject=$(printf '%s\n' "$message" | head -n 1)
[ -n "$subject" ] || die "the message file has no subject line"
[[ ! $subject =~ ^chore:\ integrate ]] || die "write a summary of the changes as the subject, not '$subject'"
[ "$(printf '%s\n' "$message" | sed -n 2p)" = "" ] || die "put a blank line after the subject line"
[ "$(printf '%s\n' "$message" | sed -n '3,$p' | grep -c .)" -gt 0 ] ||
  die "the message has no body; summarise what this integration adds or changes"
printf '%s\n' "$message" | grep -q -i -E "$ASSISTANT_NAMES" &&
  die "the message mentions $ASSISTANT_NAMES; the message is public, reword it"
printf '%s\n' "$message" | grep -q '^Source: ' &&
  die "leave out the Source line; the script appends it"
message="$message

Source: $DEV_BRANCH@$dev"

# Build the snapshot tree in a temporary index; the real index is untouched.
tmp=$(mktemp -d) || die "cannot create a temporary folder"
trap 'rm -rf "$tmp"' EXIT
export GIT_INDEX_FILE=$tmp/index
git read-tree "$dev" || die "cannot read the tree of $DEV_BRANCH"
git rm -r -q -f --cached --ignore-unmatch -- "${INTEGRATION_EXCLUDE[@]}" >/dev/null ||
  die "cannot remove the excluded paths from the snapshot"
# Replace each file that has dev-only markers (outside the excluded paths) by
# a stripped copy.
not_excluded=()
for p in "${INTEGRATION_EXCLUDE[@]}"; do not_excluded+=(":(exclude)$p"); done
stripped=()
while IFS= read -r f; do
  [ -n "$f" ] || continue
  mode=$(git ls-tree "$dev" -- "$f" | cut -d' ' -f1)
  git cat-file blob "$dev:$f" | strip_dev_only "$f" >"$tmp/stripped" ||
    die "unmatched dev-only markers in $f on $DEV_BRANCH"
  blob=$(git hash-object -w "$tmp/stripped") || die "cannot write the stripped $f"
  git update-index --cacheinfo "$mode,$blob,$f" || die "cannot stage the stripped $f"
  stripped+=("$f")
done < <(git grep -l -I -E -e "$DEV_ONLY_START" -e "$DEV_ONLY_END" "$dev" -- . "${not_excluded[@]}" | sed "s|^$dev:||")
tree=$(git write-tree) || die "cannot write the snapshot tree"
unset GIT_INDEX_FILE

[ "$tree" != "$(git rev-parse "$old^{tree}")" ] || die "the snapshot of $DEV_BRANCH ($dev_short) is identical to $branch; nothing to integrate"

new=$(printf '%s\n' "$message" | git commit-tree "$tree" -p "$old") ||
  die "cannot create the integration commit"

left=$(git ls-tree -r --name-only "$new" -- "${INTEGRATION_EXCLUDE[@]}")
[ -z "$left" ] || die "the integration commit still contains excluded paths ($branch not moved):
$left"
left=$(private_submodules "$new")
[ -z "$left" ] || die "the integration commit has a submodule of a private repository ($branch not moved).
Remove it from $DEV_BRANCH:
$left"
# git grep on a commit does not enter submodules (gitlinks).
hits=$(git grep -n -i -E "$ASSISTANT_NAMES" "$new" | sed "s|^$new:||")
[ -z "$hits" ] || die "the integration commit still mentions $ASSISTANT_NAMES ($branch not moved).
Mark these lines dev-only on $DEV_BRANCH or reword them:
$hits"

git update-ref -m "integrate: $DEV_BRANCH ($dev_short)" "refs/heads/$branch" "$new" "$old" ||
  die "cannot move $branch to the integration commit"

echo "Integrated $DEV_BRANCH ($dev_short) into $branch: $(git rev-parse --short "$old") -> $(git rev-parse --short "$new")"
echo "Excluded paths absent: ${INTEGRATION_EXCLUDE[*]}"
echo "No submodule of a private repository ('$PRIVATE_SUBMODULE_URLS')"
echo "Dev-only blocks removed from: ${stripped[*]:-(none)}"
echo "No match of '$ASSISTANT_NAMES' in the snapshot (submodules not searched)"
git diff --shortstat "$old" "$new"
echo "Review (git show --stat $branch), then push with:"
echo "  git push origin $branch"
