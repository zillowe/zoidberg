#!/usr/bin/env bash
# The job of `try.sh --chain`: builds the links of .try/chain.tsv one after the
# other, each with the unpublished builds before it. They exist only in this
# container. Stops at the first link that fails. Lines beginning with TRY-LINK
# are what try.py reads; the log of a link that passed is left out, as GitLab
# cuts a job's log at 4 MiB.
set -u
W=/tmp/zoi-chain
PORT=8471
REGISTRY=/var/lib/zoi/pkgs/db/zoidberg
# Seconds this job may take (CHAIN_LIMIT), less what it needs to say so.
END=$(($(date +%s) + CHAIN_LIMIT - 240 - ${SECONDS}))
mkdir -p "$W/files"
cp "$CI_PROJECT_DIR"/.try/* "$W/"
perl "$W/try-chain.pl" "$W" "$PORT" &
trap 'kill %1' EXIT
total=$(wc -l <"$W/chain.tsv")
say() { echo "TRY-LINK $n/$total $ref $*"; }

# What the next links need of this one: its archives, under the names they
# would be published by, its index line, and its marker (which holds the line).
keep() {
	cd "$CI_PROJECT_DIR" || return 1
	cp "$W/recipe" "$PKG_FILE"
	local to=$W/files/${marker%/*} f
	mkdir -p "$to"
	for f in built_packages/*.zpa built_packages/*.zpa.*; do
		case $f in *.debug.zpa | *.debug.zpa.*) continue ;; esac
		[ -f "$f" ] && { cp "$f" "$to/" || return 1; }
	done
	sed -i "s#https://gitlab.com/api/v4/#http://127.0.0.1:$PORT/api/v4/#" repo.yaml
	PLAN_DRY=1 sh "$PLAN_DIR/job.sh" done
	jq -e .path "$PLAN_DIR/complete" >/dev/null || return 1
	cp "$PLAN_DIR/complete" "$W/files/$marker"
}

# try.sh --keep-going: after a failure go on with what does not need that link.
room=3000000 failed=" " bad=
[ -e "$W/keep-going" ] && room=600000
n=0
while IFS=$'\t' read -r -u 3 PLAN_JOB ref PKG_FILE PKG_VERSION marker links; do
	n=$((n + 1))
	for need in $links; do
		if [[ $failed == *" $need "* ]]; then
			say "SKIPPED: it needs $need"
			failed+="$ref "
			continue 2
		fi
	done
	export PLAN_JOB PKG_FILE PKG_VERSION
	left=$((END - $(date +%s)))
	if [ "$left" -lt 300 ]; then say "NOT-STARTED: no time left"; exit 1; fi
	cd "$CI_PROJECT_DIR" || exit 1
	git checkout -q -f --detach "$CI_COMMIT_SHA" && git clean -ffdxq -e .zoi-cache || exit 1
	export PLAN_DIR="${TMPDIR:-/tmp}/zoi-plan-$CI_JOB_ID"
	say "START"
	: >"$W/used"
	began=$(date +%s)
	log=$W/$n.log
	for again in 1 2; do
		(while sleep 120; do echo "  ... $(($(date +%s) - began)) s: $(tail -n 1 "$log" | tr '\r' '\n' | tail -n 1 | cut -c1-150)"; done) &
		beat=$!
		timeout -k 30 "$left" bash -eo pipefail "$W/link.sh" >"$log" 2>&1 3<&- </dev/null
		rc=$?
		kill "$beat" 2>/dev/null
		wait "$beat" 2>/dev/null
		# 75: a download error (see job.sh).
		[ "$rc" = 75 ] && [ "$again" = 1 ] || break
		echo "A download error: trying this link again"
		cd "$CI_PROJECT_DIR" && git checkout -q -f --detach "$CI_COMMIT_SHA" && git clean -ffdxq -e .zoi-cache
	done
	took=$(($(date +%s) - began))
	why=
	if [ "$rc" = 124 ] || [ "$rc" = 137 ]; then why="(cut off: no time left)"; fi
	if [ "$rc" = 75 ]; then why="(download errors, not the recipe)"; fi
	if [ "$rc" = 0 ] && ! grep -qx 'TRY-PASSED' "$log"; then rc=1 why="(no TRY-PASSED in its log)"; fi
	if [ "$rc" = 0 ]; then
		grep -aE '^(Registry: before|Index: |Checkout: )|not published yet; installing' "$log" | cut -c1-200
		# Only its own links' archives may come without a signature.
		grep -a 'Signature not checked' "$log" | grep -cv '^$' | sed 's/^/Archives checked by hash only: /'
		echo "Archives of this chain it used: $(sort -u "$W/used" | tr '\n' ' ')"
		say "PASS ${took}s"
		if [ "$n" = "$total" ]; then break; fi
		if ! keep; then say "KEEP-FAILED: the next links cannot use it"; exit 1; fi
		: >"$W/unsigned"
		df -h --output=avail "$CI_PROJECT_DIR" | tail -n 1 | sed 's/^ */Disk left: /'
	else
		echo "TRY-LOG-BEGIN"
		tail -c "$room" "$log" | sed 's/^TRY-LINK/ TRY-LINK/'
		echo
		echo "TRY-LOG-END"
		bad=1
		if [ -e "$W/keep-going" ] && grep -qx 'Built, but the tests above failed' "$log"; then
			say "FAIL ${took}s (only its tests: the next links use it)"
			keep || failed+="$ref "
			: >"$W/unsigned"
			continue
		fi
		say "FAIL ${took}s $why"
		[ -e "$W/keep-going" ] || exit 1
		failed+="$ref "
	fi
done 3<"$W/chain.tsv"
[ -z "$bad" ] || exit 1
echo "TRY-CHAIN-PASSED"
