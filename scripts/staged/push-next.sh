#!/usr/bin/env bash
# Pushes the next commit of the staged rebuild (one CI stage per push) to
# main. Run by the staged-push job once everything else in the pipeline
# succeeded, so each stage's pipeline starts the next one. Temporary: remove
# it with the job once the rebuild is done.
#
#   push-next.sh STAGED_SHA [--dry-run]
#
# STAGED_SHA is the tip of the staged branch. A staged commit counts as
# pushed when main has a commit with its subject; the next one is replayed on
# main's head (what main changed meanwhile wins). moves.txt has
# "DIR COMMIT" lines: DIR keeps main's content until staged commit COMMIT.
#
# Only two kinds of pipeline go on to the next stage: the one of the last
# pushed stage, and one asked to, by [staged-continue] in the commit message
# (a push that fixes a failed stage) or STAGED_CONTINUE=1 (a pipeline run by
# hand). Any other push to main leaves the rebuild where it is.
set -euo pipefail
shopt -s inherit_errexit
shopt -s inherit_errexit
STAGED=$1
DRY=${2:-}
HERE=$(cd "$(dirname "$0")" && pwd)
BRANCH=${CI_DEFAULT_BRANCH:-main}
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

git cat-file -e "$STAGED^{commit}" 2>/dev/null || git fetch -q origin "$STAGED"

replay() { # MAIN N: prints the new commit
	local main=$1 n=$2 c=${COMMITS[$(($2 - 1))]} p dir at tree
	export GIT_INDEX_FILE="$WORK/index"
	rm -f "$GIT_INDEX_FILE"
	p=$(git rev-parse "$c^")
	git read-tree "$main"
	git diff-tree -r -z --no-renames --name-only "$p" "$c" >"$WORK/paths"
	while IFS= read -r -d '' path; do
		merge_path "$p" "$main" "$c" "$path"
	done <"$WORK/paths"
	while read -r dir at; do
		[ -n "$dir" ] || continue
		if [ "$n" -lt "$at" ]; then
			sync_dir "$main" "$dir"
		elif [ "$n" -eq "$at" ]; then
			sync_dir "$c" "$dir"
			echo "brings the moved $dir" >&2
		fi
	done <"$HERE/moves.txt"
	tree=$(git write-tree)
	if [ "$tree" = "$(git rev-parse "$main^{tree}")" ]; then
		echo "staged commit $n changes nothing on main" >&2
		return 1
	fi
	# The author stays; the committer and the signature are the bot's.
	GIT_AUTHOR_NAME=$(git log -1 --format=%an "$c") \
		GIT_AUTHOR_EMAIL=$(git log -1 --format=%ae "$c") \
		git commit-tree "$SIGN" -p "$main" -F <(git log -1 --format=%B "$c") "$tree"
}
entry() { git ls-tree --full-tree --format='%(objectmode) %(objectname)' "$1" -- "$2"; }
merge_path() { # BASE MAIN TIP PATH: put PATH in the index
	local b m t conflicts=0 f
	b=$(entry "$1" "$4")
	m=$(entry "$2" "$4")
	t=$(entry "$3" "$4")
	if [ "$m" = "$t" ]; then return; fi
	if [ "$m" = "$b" ]; then # only the stage changed it
		if [ -z "$t" ]; then
			git update-index --force-remove -- "$4"
		else
			git update-index --add --cacheinfo "${t% *},${t#* },$4"
		fi
		return
	fi
	# Both changed it: hunks only one side changed are kept, the others are
	# resolved to main's side.
	if [ -z "$b" ] || [ -z "$m" ] || [ -z "$t" ] || [ "${m% *}" != "${t% *}" ]; then
		echo "$4: added or deleted differently on both sides, kept main's" >&2
		return
	fi
	for f in b m t; do git cat-file blob "${!f#* }" >"$WORK/$f"; done
	git merge-file -p "$WORK/m" "$WORK/b" "$WORK/t" >/dev/null 2>&1 || conflicts=$?
	if [ "$conflicts" -gt 127 ]; then
		echo "$4: git merge-file failed" >&2
		return 1
	fi
	git merge-file -p --ours "$WORK/m" "$WORK/b" "$WORK/t" >"$WORK/merged"
	git update-index --cacheinfo "${m% *},$(git hash-object -w "$WORK/merged"),$4"
	echo "$4: merged with main's changes ($conflicts conflicts resolved to main's side)" >&2
}
sync_dir() { # REF DIR: make DIR in the index what it is in REF
	git rm -r -f --cached -q --ignore-unmatch -- "$2" >/dev/null
	git ls-tree -r "$1" -- "$2" | git update-index --index-info
}

if [ "$DRY" = --dry-run ]; then SIGN=--no-gpg-sign; else SIGN=${SIGN:--S}; fi
for attempt in 1 2 3; do
	git fetch -q origin "refs/heads/$BRANCH"
	MAIN=$(git rev-parse FETCH_HEAD)
	BASE=$(git merge-base "$STAGED" "$MAIN")
	mapfile -t COMMITS < <(git rev-list --reverse "$BASE..$STAGED")
	git log --format='%H %s' "$BASE..$MAIN" >"$WORK/main"
	LAST=0
	LAST_SHA=
	for i in "${!COMMITS[@]}"; do
		subject=$(git log -1 --format=%s "${COMMITS[$i]}")
		sha=
		while read -r h s; do
			if [ "$s" = "$subject" ]; then sha=$h && break; fi
		done <"$WORK/main"
		if [ -n "$sha" ]; then
			LAST=$((i + 1))
			LAST_SHA=$sha
		fi
	done
	echo "Staged rebuild: commit $LAST of ${#COMMITS[@]} is on $BRANCH ($LAST_SHA)"
	if [ "$LAST" -eq 0 ]; then
		echo "None of the staged commits is on $BRANCH: wrong STAGED_SHA?" >&2
		exit 1
	fi
	if [ "$LAST" -ge "${#COMMITS[@]}" ]; then
		echo "Everything is pushed: the staged-push job can be removed."
		exit 0
	fi
	if [ "${CI_COMMIT_SHA:-}" != "$LAST_SHA" ] && [ "${STAGED_CONTINUE:-}" != 1 ] &&
		[[ "${CI_COMMIT_MESSAGE:-}" != *"[staged-continue]"* ]]; then
		echo "Not the pipeline of the last pushed stage: nothing to do."
		exit 0
	fi
	# A pipeline that is retried after a later one moved on pushes nothing.
	if [ -n "${LAST_SEEN:-}" ] && [ "$LAST" != "$LAST_SEEN" ]; then
		echo "Another pipeline pushed the next stage."
		exit 0
	fi
	LAST_SEEN=$LAST
	NEXT=$((LAST + 1))
	NEW=$(replay "$MAIN" "$NEXT")
	unset GIT_INDEX_FILE
	echo "Next: $NEXT: $NEW $(git log -1 --format=%s "$NEW")"
	if [ "$DRY" = --dry-run ]; then
		git diff --stat "$MAIN" "$NEW" | tail -1
		exit 0
	fi
	if git push origin "$NEW:refs/heads/$BRANCH"; then exit 0; fi
	echo "Push rejected (attempt $attempt), retrying on the new head..."
	sleep 20
done
exit 1
