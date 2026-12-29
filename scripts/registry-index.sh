#!/bin/sh
# Updates index/<platform>.jsonl: every package evaluated for the platform,
# with its archives' hash and sizes, so `zoi sync` needs neither to
# evaluate recipes nor to fetch each archive's .hash/.size/.files/.deps (four
# requests per archive). Older Zoi ignores it; packages.json is unchanged.
#
# Usage: registry-index.sh [RECIPE...]   (in the registry's root)
#
# The RECIPEs given (paths like core/acl/acl.pkg.lua: packages this pipeline
# rebuilt) have their archives looked up again. Otherwise only recipes that
# changed, archives not published yet, and those of an older revision are
# looked up (zoi keeps the rest from the previous index), like man-index.sh.
# Until a new revision is published, Zoi finds the archive named after the
# version alone and would keep it for good. Lookups that failed are
# made again by registry-index-complete.sh, for at most
# ZOI_INDEX_LOOKUP_SECONDS (480).
#
# The file lists (tens of MB uncompressed) stay out of the Git tree: they
# are uploaded as generic package zoi-index/<digest>/<platform>-<digest>.files.json.zst,
# and the index names them with their SHA-512. Old ones are pruned.
#
# index/repology.json, made from it for repology.org, is updated as well
# (repology-index.sh). index/appstream/ is made by appstream-catalog.sh.
#
# Needs CI_JOB_TOKEN to upload; without it (or with a Zoi without
# `gen-meta --index`) nothing changes. On any failure index/ is put back as
# it was, so it never names file lists that were not uploaded.
set -eu

platforms=${ZOI_INDEX_PLATFORMS:-linux-amd64 linux-arm64 macos-amd64 macos-arm64 windows-amd64}
api=${CI_API_V4_URL:-https://gitlab.com/api/v4}/projects/${CI_PROJECT_ID:-71125308}/packages
public=${ZOIDBERG_PACKAGES_API:-https://gitlab.com/api/v4/projects/71125308/packages/generic}
keep=${ZOI_INDEX_KEEP:-15}

if ! zoi reg gen-meta --help 2>/dev/null | grep -q -- '--index'; then
	echo "Registry index: this Zoi cannot generate one, skipping"
	exit 0
fi
if [ -z "${CI_JOB_TOKEN:-}" ]; then
	echo "Registry index: no CI_JOB_TOKEN to upload file lists, skipping"
	exit 0
fi

out=$(mktemp -d)
backup=$(mktemp -d)
trap 'rm -rf "$out" "$backup"' EXIT
[ -d index ] && cp -a index "$backup/"
restore() {
	echo "Registry index: $1; keeping the previous index"
	rm -rf index
	if [ -d "$backup/index" ]; then cp -a "$backup/index" index; fi
	exit 0
}

args=""
for p in $platforms; do args="$args --index $p"; done
for r in "$@"; do
	r=${r#./}
	if [ -f "$r" ]; then args="$args --refresh $r"; fi
done

# Recipes whose index line names an archive of another version or revision.
for r in $(for p in $platforms; do
	[ -f "index/$p.jsonl" ] || continue
	tail -n +2 "index/$p.jsonl" | jq -r --arg platform "$p" '
		.package as $p | select($p.version != null)
		| "\($p.name)-\(if ($p.epoch // 0) > 0 then "\($p.epoch)_" else "" end)\($p.version)-\(if ($p.revision // "") == "" then "1" else $p.revision end)-\($platform)." as $start
		| select(any(.archives[]; . != null and (.name | startswith($start) | not))) | .path'
done | sort -u); do
	if [ -f "$r" ]; then args="$args --refresh $r"; fi
done

# Recipes that say how software centers show them, but whose index line has
# nothing of it: a Zoi that did not know these fields yet made it, and a line
# is kept as long as its recipe does not change.
for r in $(for p in $platforms; do
	[ -f "index/$p.jsonl" ] || continue
	for field in title long_description icon screenshots categories; do
		tail -n +2 "index/$p.jsonl" |
			jq -r --arg field "$field" 'select((.package[$field] // []) | length == 0) | .path' |
			xargs -r grep -lsE "^	$field = [\"{[]" || true
	done
done | sort -u); do
	args="$args --refresh $r"
done

# shellcheck disable=SC2086 # word splitting of the arguments is wanted
zoi reg gen-meta $args \
	--filelists-url "$public/zoi-index/{digest}/{file}" \
	--filelists-out "$out" || restore "generation failed"

# Zoi asks for everything once, and under load some requests fail.
ZOI_INDEX_DEADLINE=$(($(date +%s) + ${ZOI_INDEX_LOOKUP_SECONDS:-480}))
export ZOI_INDEX_DEADLINE
for p in $platforms; do
	[ -f "index/$p.jsonl" ] || continue
	sh "$(dirname "$0")/registry-index-complete.sh" "$p" "$out" "$backup/index" ||
		restore "completing $p failed"
done

# Zoi before 1.43.0 writes the names in some fields (sub_bins, sub_provides...)
# in another order each time. In the order of the alphabet, only the lines of
# packages that changed differ from the previous index.
for p in $platforms; do
	[ -f "index/$p.jsonl" ] || continue
	{
		head -n 1 "index/$p.jsonl"
		tail -n +2 "index/$p.jsonl" | jq -cS .
	} >"$out/sorted"
	if [ "$(wc -l <"$out/sorted")" -eq "$(wc -l <"index/$p.jsonl")" ]; then
		cat "$out/sorted" >"index/$p.jsonl"
	fi
	rm -f "$out/sorted"
done

sh "$(dirname "$0")/repology-index.sh" || true

# Upload the file lists the index now names (unchanged ones are already
# there: same content, same name).
for f in "$out"/*.files.json.zst; do
	[ -f "$f" ] || continue
	name=$(basename "$f")
	digest=${name%.files.json.zst}
	digest=${digest##*-}
	if curl -sf -o /dev/null "$public/zoi-index/$digest/$name"; then
		continue
	fi
	echo "Uploading $name..."
	curl -sS --fail --retry 5 --header "JOB-TOKEN: $CI_JOB_TOKEN" \
		--upload-file "$f" "$api/generic/zoi-index/$digest/$name" ||
		restore "uploading $name failed"
done

# Old file lists: keep the newest $keep versions (a client that synced an
# older index fetches its lists within a sync interval).
versions=$(curl -sf --header "JOB-TOKEN: $CI_JOB_TOKEN" \
	"$api?package_name=zoi-index&package_type=generic&per_page=100&sort=desc&order_by=created_at" || echo "[]")
named=$(for p in $platforms; do
	[ -f "index/$p.jsonl" ] || continue
	head -n 1 "index/$p.jsonl" | jq -r '.filelists.url // empty' |
		sed 's|.*/zoi-index/\([^/]*\)/.*|\1|'
done)
echo "$versions" | jq -r '.[] | "\(.id) \(.version)"' | tail -n +$((keep + 1)) |
	while read -r id version; do
		# Never the ones the index names now.
		if printf '%s\n' "$named" | grep -qxF "$version"; then continue; fi
		echo "Pruning file lists $version..."
		curl -s --request DELETE --header "JOB-TOKEN: $CI_JOB_TOKEN" \
			"$api/$id" >/dev/null || true
	done

for p in $platforms; do
	[ -f "index/$p.jsonl" ] || continue
	echo "Registry index: $p, $(($(wc -l < "index/$p.jsonl") - 1)) package(s)"
done
exit 0
