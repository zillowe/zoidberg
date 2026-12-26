#!/bin/sh
# What a planned build job (PLAN_JOB set, see plan.py) does besides building.
#
#   job.sh view            the registry and the checkout this job builds with
#   job.sh published       whether this job's build is published completely
#   job.sh done            marks it as published completely
#   job.sh network LOG     whether a passing download error ended LOG before the
#                          recipe's own steps began
#
# plan.tsv (tab-separated) has
#   base  COMMIT                          main before the planned commits
#   job   N NAME RECIPE COMMIT BITS WAS MARKER
#                                         job N builds RECIPE as of COMMIT;
#                                         BITS has a 1 at position M+1 when it
#                                         (transitively) needs job M; WAS is
#                                         where the package was at base, or -;
#                                         MARKER is uploaded last, so the build
#                                         is published once it is there
#   fix   N PATH                          PATH, of job N's package, is taken
#                                         from this pipeline's commit (a repair);
#                                         N is * for packages outside the plan
set -eu

DIR=${PLAN_DIR:-${TMPDIR:-/tmp}/zoi-plan-${CI_JOB_ID:-0}}
REGISTRY=${PLAN_REGISTRY:-/var/lib/zoi/pkgs/db/zoidberg}
URL=https://gitlab.com/zillowe/zillwen/zusty/zoidberg
PLATFORM=${ZOI_BUILD_PLATFORM:-linux-amd64}
PACKAGES=${CI_API_V4_URL:-https://gitlab.com/api/v4}/projects/${CI_PROJECT_ID:-71125308}/packages/generic

job() { awk -F '\t' -v j="$PLAN_JOB" -v f="$1" '$1 == "job" && $2 == j { print $f; exit }' "$DIR/plan.tsv"; }

marker() { echo "$PACKAGES/$(job 8)"; }

# index/<platform>.jsonl spares `zoi sync` four requests for each archive. It
# gets the lines the index of the plan's base lacked (index.jsonl, see
# plan.py), then those of the needed builds, which their markers hold. A line
# that is missing or not for this recipe does no harm: Zoi looks it up itself.
add_index() {
	index=$REGISTRY/index/$PLATFORM.jsonl
	[ -s "$index" ] || return 0
	mkdir -p "$DIR/lines"
	awk -F '\t' -v u="$PACKAGES/" -v d="$DIR/lines/" '{ printf "url = \"%s%s\"\noutput = \"%s%s\"\n", u, $2, d, $1 }' "$DIR/markers" >"$DIR/curl.conf"
	if [ -s "$DIR/markers" ]; then curl -sfL --retry 3 --connect-timeout 20 --max-time 120 --parallel --parallel-max 16 -K "$DIR/curl.conf" || true; fi
	find "$DIR/lines" -type f -exec cat {} + | jq -cR 'fromjson? | select(type == "object" and (.path | type) == "string" and (.recipe | type) == "string")' >"$DIR/built.jsonl"
	jq -cn 'reduce inputs as $line ({}; .[$line.path] = $line) | .[]' "$DIR/index.jsonl" "$DIR/built.jsonl" >"$DIR/lines.jsonl"
	{
		head -n 1 "$index"
		tail -n +2 "$index" | jq -c --slurpfile new "$DIR/lines.jsonl" '($new | map({(.path): 1}) | add // {}) as $have | select($have[.path] | not)'
		cat "$DIR/lines.jsonl"
	} >"$DIR/merged.jsonl"
	cp "$DIR/merged.jsonl" "$index"
	r add -f "index/$PLATFORM.jsonl"
	echo "Index: $(wc -l <"$DIR/index.jsonl") line(s) from the plan, $(wc -l <"$DIR/built.jsonl") of $(wc -l <"$DIR/markers") needed build(s) have their line"
}

# The line itself, looked up right after the upload.
own_line() {
	one=$DIR/one
	mkdir -p "$one/$(dirname "$PKG_FILE")"
	cp repo.yaml "$one/"
	cp -r lua-utils "$one/"
	cp "$(dirname "$PKG_FILE")"/*.lua "$one/$(dirname "$PKG_FILE")/"
	(cd "$one" && zoi reg gen-meta --index "$PLATFORM" --filelists-url 'https://localhost/{file}' --filelists-out "$DIR/lists") >"$DIR/line.log" 2>&1 || return 1
	jq -c --arg p "$PKG_FILE" 'select(.path == $p and (.archives | length) > 0 and all(.archives[]; . != null and .hash != null and .size != null))' "$one/index/$PLATFORM.jsonl" >"$DIR/complete"
	[ -s "$DIR/complete" ] || return 1
	# A lookup that failed leaves its field out: compare with what was built.
	for f in built_packages/*.zpa.deps; do
		[ -f "$f" ] || continue
		case $f in *.debug.zpa.deps) continue ;; esac
		jq -e --arg n "$(basename "$f" .deps)" 'any(.archives[]; .name == $n and .deps != null)' "$DIR/complete" >/dev/null || return 1
	done
}

# repair LIST GIT: the files in LIST as this pipeline's commit has them; what it
# no longer has is removed.
repair() {
	[ -s "$DIR/$1" ] || return 0
	"$2" ls-tree -r --name-only "$CI_COMMIT_SHA" >"$DIR/there"
	awk -v out="$DIR" '
		FILENAME == ARGV[1] { there[$0] = 1; next }
		{ print > (out (($0 in there) ? "/take" : "/drop")) }' "$DIR/there" "$DIR/$1"
	if [ -s "$DIR/take" ]; then "$2" checkout -q "$CI_COMMIT_SHA" --pathspec-from-file="$DIR/take"; fi
	if [ -s "$DIR/drop" ]; then "$2" rm -q -f --ignore-unmatch --pathspec-from-file="$DIR/drop"; fi
	rm -f "$DIR/there" "$DIR/take" "$DIR/drop"
}

view() {
	rm -rf "$DIR"
	mkdir -p "$DIR"
	cp "$CI_PROJECT_DIR"/scripts/staged/fast/job.sh "$CI_PROJECT_DIR"/scripts/staged/fast/plan.tsv "$DIR/"
	cp "$CI_PROJECT_DIR"/scripts/staged/fast/index.jsonl "$DIR/" 2>/dev/null || : >"$DIR/index.jsonl"
	commit=$(job 5)
	[ -n "$commit" ] || { echo "job $PLAN_JOB is not in plan.tsv" >&2; exit 1; }
	base=$(awk -F '\t' '$1 == "base" { print $2; exit }' "$DIR/plan.tsv")

	# The registry as it was right before COMMIT, except that what is not
	# among this job's needs (so maybe not published yet) is as at base. That
	# does not depend on when the job runs or on what main has become.
	rm -rf "$REGISTRY" "$REGISTRY.db"
	mkdir -p "$(dirname "$REGISTRY")"
	git clone -q --no-checkout "$CI_PROJECT_DIR" "$REGISTRY"
	r() { git -C "$REGISTRY" "$@"; }
	r checkout -q -B main "$commit^"
	r log --format=%H "$base..$commit^" >"$DIR/before"
	awk -F '\t' -v j="$PLAN_JOB" -v out="$DIR" '
		FILENAME == ARGV[1] { before[$1] = 1; next }
		$1 == "job" && $2 == j { bits = $6 }
		$1 == "job" { n[++c] = $2; path[$2] = $4; at[$2] = $5; was[$2] = $7; marker[$2] = $8 }
		$1 == "fix" { fixed[++x] = $2; file[x] = $3 }
		END {
			for (i = 1; i <= c; i++) {
				k = n[i]
				if (substr(bits, k + 1, 1) == "1") {
					print path[k] > (out "/needed")
					print k "\t" marker[k] > (out "/markers")
					if (!(at[k] in before)) print path[k] > (out "/same")
					continue
				}
				if (!(at[k] in before)) continue
				print path[k] > (out "/remove")
				if (was[k] != "-") print was[k] > (out "/restore")
			}
			for (i = 1; i <= x; i++) {
				if (fixed[i] == "*" || substr(bits, fixed[i] + 1, 1) == "1") print file[i] > (out "/fixes")
				if (fixed[i] == j) print file[i] > (out "/own")
			}
		}' "$DIR/before" "$DIR/plan.tsv"
	for f in needed same markers remove restore fixes own; do [ -f "$DIR/$f" ] || : >"$DIR/$f"; done
	if [ -s "$DIR/remove" ]; then r rm -q -r -f --ignore-unmatch --pathspec-from-file="$DIR/remove"; fi
	if [ -s "$DIR/restore" ]; then r checkout -q "$base" --pathspec-from-file="$DIR/restore"; fi
	# Needs a repair added within this job's stage come with COMMIT itself.
	if [ -s "$DIR/same" ]; then r checkout -q "$commit" --pathspec-from-file="$DIR/same"; fi
	repair fixes r
	add_index
	# HEAD stays the signed commit, which `zoi sync` verifies.
	head=$(r rev-parse HEAD)
	want=$(r write-tree)

	# `zoi sync` updates a registry from its Git remote before indexing it.
	# For this one command the remote is the registry itself, so that it stays
	# as it is, and Zoi still looks up the archives index/ does not have: the
	# ones this pipeline published.
	r remote set-url origin "$URL"
	r update-ref refs/remotes/origin/main HEAD
	r symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
	echo "Registry: before $commit, $(wc -l <"$DIR/needed") needed build(s) of this plan, $(wc -l <"$DIR/remove") left out as not needed"
	ok=0
	config=${PLAN_GITCONFIG:---system}
	git config "$config" "url.file://$REGISTRY/.git.insteadOf" "$URL"
	git config "$config" --add "url.file://$REGISTRY/.git.insteadOf" "$URL.git"
	began=$(date +%s)
	zoi sync --full-history >"$DIR/sync.log" 2>&1 || ok=$?
	echo "zoi sync took $(($(date +%s) - began)) s"
	git config "$config" --unset-all "url.file://$REGISTRY/.git.insteadOf"
	grep -v '[│├└┌╞]' "$DIR/sync.log" | tail -n 5
	if [ "$ok" != 0 ]; then echo "zoi sync failed"; exit 75; fi
	if [ "$(r rev-parse HEAD)" != "$head" ] || [ "$(r write-tree)" != "$want" ] || ! r diff --quiet; then echo "zoi sync moved the registry off this job's view" >&2; exit 1; fi

	# The recipe itself, and the scripts next to it, as of its commit.
	cd "$CI_PROJECT_DIR"
	git checkout -q --detach "$commit"
	repair own git
	echo "Checkout: $(git log -1 --format='%h %s')$([ -s "$DIR/own" ] && echo ", with repairs from $CI_COMMIT_SHA")"
}

case ${1:-} in
view) view ;;
published)
	curl -sfL --retry 3 -o /dev/null "$(marker)"
	;;
done)
	own_line || {
		echo "No index line (Zoi looks the archives up instead):"
		tail -n 3 "$DIR/line.log"
		echo "job $CI_JOB_ID" >"$DIR/complete"
	}
	[ -z "${PLAN_DRY:-}" ] || exit 0
	curl -sS --fail --retry 5 --header "JOB-TOKEN: $CI_JOB_TOKEN" --upload-file "$DIR/complete" "$(marker)"
	echo
	;;
network)
	# Only before the recipe's own steps: what those print (a test suite's
	# "connection refused") and how they fail says nothing about downloads.
	if grep -qE -e '^ *Running (prepare|build|package|test)\(\)' -e '^stack traceback:' -e '^failed \([0-9]+\): ' "$2"; then exit 1; fi
	# Not a wrong hash or signature.
	if tail -n 25 "$2" | grep -qiE 'mismatch|no good signature'; then exit 1; fi
	# An archive that is not there (404) is one, too: every need is published
	# before this job starts. Zoi asks for an archive's new name first, then for
	# the one from before revisions were in it, and takes an error (a 502) as a
	# yes: it then looks for a new name that was never published.
	if tail -n 25 "$2" | grep -qE '^Error: failed to install .*Failed to download package archive from .*HTTP 404'; then exit 0; fi
	tail -n 25 "$2" | grep -qiE \
		-e 'could not resolve host|temporary failure in name resolution|dns error|failed to lookup address' \
		-e 'connection (reset|refused|closed|timed out)|(operation|request) timed out|network is unreachable|broken pipe while downloading' \
		-e 'HTTP (status )?(server )?error.{0,20}(429|50[0-4])|error: (429|50[0-4])|HTTP (429|5[0-9][0-9])|(429 Too Many Requests|50[234] [A-Z][a-z]+)' \
		-e 'error sending request|error decoding response body|unexpected EOF during|early EOF|RPC failed|TLS (handshake|connect)' \
		-e 'unable to handle this request due to load'
	;;
*)
	echo "usage: job.sh view|published|done|network LOG" >&2
	exit 2
	;;
esac
