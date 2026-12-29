#!/bin/sh
# Completes the index/<platform>.jsonl that `zoi reg gen-meta --index` just
# made. Zoi asks for each archive's .hash, .size, .files and .deps once. When
# all of those requests fail it leaves the archive out, and every user's
# `zoi sync` asks again; when only some fail (Zoi before 1.40.0) it writes the
# archive without that field and never asks again.
#
# Usage: registry-index-complete.sh PLATFORM LISTS_DIR [PREVIOUS_INDEX_DIR]
# (in the registry's root; called by registry-index.sh). LISTS_DIR has the file
# lists the index names; one that gets completed is replaced there and in the
# index.
#
# What is missing is asked for again, with pauses, until ZOI_INDEX_DEADLINE
# (seconds since 1970; in 8 minutes by default). Then an archive is one of:
# - complete: .hash, .size and .files were read, and .deps was read or the
#   server says there is none;
# - null: the server says there is no .hash, so it is not published. Expected
#   while its build is still to come; not asked for again in this run;
# - unchanged: only its file list is missing (`zoi provides`), and could not be
#   read; asked for again next time;
# - left out: a request kept failing, or its upload is not finished. Zoi (here
#   and on users' machines) then looks it up itself; never a partial entry.
#
# index/<platform>.no-deps has the first 16 digits of the hash of each archive
# known to be published without .deps (built before Zoi made them), so they are
# not asked for on every run. An archive gets in only when the previous index
# had it too: in a new one, the .deps may still be on its way.
set -eu

platform=$1
lists_dir=$2
previous=${3:-}
public=${ZOIDBERG_PACKAGES_API:-https://gitlab.com/api/v4/projects/71125308/packages/generic}
index=index/$platform.jsonl
no_deps=index/$platform.no-deps
plan=scripts/staged/fast/plan.tsv

now() { date +%s; }
deadline=${ZOI_INDEX_DEADLINE:-$(($(now) + 480))}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/body"
: >"$work/status"

# The token only goes to the API it is for.
token=""
case "$public" in
"${CI_API_V4_URL:-none}"/*) token=${CI_JOB_TOKEN:-} ;;
esac

# fetch FILE: gets the URLs of its "NAME<TAB>URL" lines. Those answered are
# added to status as "NAME<TAB>200" (content in body/NAME) or "NAME<TAB>404";
# all others failed. Stops at the deadline, or when five rounds in a row got
# no answer at all.
fetch() {
	cp "$1" "$work/left"
	pause=5
	stuck=0
	while [ -s "$work/left" ] && [ "$stuck" -lt 5 ]; do
		time_left=$((deadline - $(now)))
		if [ "$time_left" -le 0 ]; then break; fi
		head -n 400 "$work/left" >"$work/chunk"
		tail -n +401 "$work/left" >"$work/rest"
		{
			if [ -n "$token" ]; then printf 'header = "JOB-TOKEN: %s"\n' "$token"; fi
			awk -F '\t' -v d="$work/body/" '{ printf "url = \"%s\"\noutput = \"%s%s\"\n", $2, d, $1 }' "$work/chunk"
		} >"$work/curl.conf"
		timeout "$time_left" curl -q -sg --parallel --parallel-max 8 \
			--connect-timeout 20 --max-time 60 -K "$work/curl.conf" \
			-w '%{http_code}\t%{exitcode}\t%{filename_effective}\t%header{retry-after}\n' >"$work/codes" || true
		awk -F '\t' -v OFS='\t' '($1 == 200 && $2 == 0) || $1 == 404 { sub(/.*\//, "", $3); print $3, $1 }' "$work/codes" >"$work/answered"
		cat "$work/answered" >>"$work/status"
		awk -F '\t' 'NR == FNR { ok[$1] = 1; next } !($1 in ok)' "$work/answered" "$work/chunk" >"$work/failed"
		# An empty "answered" makes the chunk look like the first file.
		if [ ! -s "$work/answered" ]; then cp "$work/chunk" "$work/failed"; fi
		cat "$work/rest" "$work/failed" >"$work/left"
		if [ ! -s "$work/failed" ]; then
			pause=5
			stuck=0
			continue
		fi
		if [ -s "$work/answered" ]; then stuck=0; else stuck=$((stuck + 1)); fi
		if grep -q '^40[13]' "$work/codes"; then token=""; fi
		# A few failures wait until the rest has been asked for.
		if [ -s "$work/rest" ] && [ "$(wc -l <"$work/failed")" -lt "$(wc -l <"$work/answered")" ]; then continue; fi
		asked=$(awk -F '\t' '$4 ~ /^[0-9]+$/ && $4 > m { m = $4 } END { print m + 0 }' "$work/codes")
		nap=$pause
		if [ "$asked" -gt "$nap" ]; then nap=$asked; fi
		if [ "$nap" -gt 60 ]; then nap=60; fi
		time_left=$((deadline - $(now)))
		if [ "$time_left" -le "$nap" ]; then break; fi
		echo "  $(wc -l <"$work/failed") request(s) failed (HTTP $(cut -f 1 "$work/codes" | sort | uniq -c | sort -rn | awk '$2 != 200 && $2 != 404 { printf "%s%s", s, $2; s = "/" }')), again in $nap s"
		sleep "$nap"
		# Longer each time while most requests fail, not for a few.
		if [ "$(wc -l <"$work/failed")" -gt "$(wc -l <"$work/answered")" ]; then pause=$((pause * 2)); else pause=5; fi
	done
}

# ── What is missing ──

# The file lists as {path: {archive: 1}}. Without zstd they stay as they are.
lists=""
for f in "$lists_dir/$platform"-*.files.json.zst; do
	if [ -f "$f" ]; then lists=$f; fi
done
with_lists=false
if command -v zstd >/dev/null 2>&1; then with_lists=true; fi
if [ -n "$lists" ] && $with_lists; then
	zstd -dcq "$lists" >"$work/lists.json"
else
	jq -cn --arg p "$platform" '{format: 1, platform: $p, packages: []}' >"$work/lists.json"
fi
jq -c 'reduce .packages[] as $p ({}; .[$p.path] = ($p.files | map_values(1)))' "$work/lists.json" >"$work/listed.json"
if [ -f "$no_deps" ]; then cp "$no_deps" "$work/no-deps"; else : >"$work/no-deps"; fi
# Recipes a running plan has yet to build come last.
if [ -f "$plan" ]; then awk -F '\t' '$1 == "job" { print $4 }' "$plan" >"$work/planned"; else : >"$work/planned"; fi

# One JSON line per archive to ask about, with its number. `have` is what the
# index says of it (null when it was left out).
tail -n +2 "$index" | jq -cn \
	--slurpfile listed "$work/listed.json" --rawfile none "$work/no-deps" \
	--rawfile planned "$work/planned" --arg platform "$platform" \
	--arg public "$public" --argjson with_lists $with_lists '
	def set: split("\n") | map(select(. != "") | {(.): 1}) | add // {};
	($none | set) as $none | ($planned | set) as $planned
	| [inputs | .path as $path | .package as $p | .archives as $a
		| (if ($p.sub_packages // []) | length > 0 then $p.sub_packages[] else "" end) as $key
		| $a[$key] as $have
		| select(($a | has($key) | not) or $have != null)
		| ($with_lists and ($listed[0][$path][$key] | not)) as $no_list
		| ($have != null and $have.hash != null and $have.size != null) as $basic
		| ($basic and $have.deps == null and ($none[$have.hash[:16]] | not)) as $no_deps
		| select(($basic | not) or $no_deps or $no_list)
		| ($p.version // "latest") as $plain
		| ((if ($p.epoch // 0) > 0 then "\($p.epoch)_" else "" end) + $plain + "-"
			+ (if ($p.revision // "") == "" then "1" else $p.revision end)) as $full
		| (if ($p.repo // "") == "" then "" else ($p.repo | gsub("/"; ".")) + "." end + $p.name) as $id
		| {path: $path, key: $key, have: $have, full: $full,
			list_only: ($basic and ($no_deps | not)),
			names: ([$full, $plain] | map("\($p.name)-\(.)-\($platform)\(if $key == "" then "" else "." + $key end).zpa")),
			planned: ($planned[$path] // 0)}
		| .urls = [([$full, .names[0]], [$plain, .names[1]]) | "\($public)/\($id | @uri)/\(.[0] | @uri)/\(.[1] | @uri)"]
		] | sort_by(.planned) | to_entries[] | .value + {n: .key}' >"$work/todo"

if [ ! -s "$work/todo" ]; then
	echo "Index of $platform: complete"
	exit 0
fi
echo "Index of $platform: $(wc -l <"$work/todo") archive(s) to ask about"

# ── The answers ──

# Archives built before their names had the revision use the plain version, so
# that is tried when there is none for the full one, as Zoi does.
jq -r '"\(.n).0.hash\t\(.urls[0]).hash"' "$work/todo" >"$work/ask"
fetch "$work/ask"
awk -F '\t' '$2 == 404 { print $1 }' "$work/status" >"$work/not-full"
jq -r --rawfile no "$work/not-full" '
	($no | split("\n") | map({(.): 1}) | add) as $no
	| select($no["\(.n).0.hash"]) | "\(.n).1.hash\t\(.urls[1]).hash"' "$work/todo" >"$work/ask"
fetch "$work/ask"
# The rest next to the .hash found. All of it even when only one field was
# missing: the archive may have been built again since the index was made.
awk -F '\t' '$2 == 200 && $1 ~ /\.hash$/ { print $1 }' "$work/status" >"$work/hashed"
jq -r --rawfile yes "$work/hashed" --argjson with_lists $with_lists '
	($yes | split("\n") | map({(.): 1}) | add) as $yes
	| . as $t | (0, 1) as $v | select($yes["\(.n).\($v).hash"])
	| ("size", "deps", (if $with_lists then "files" else empty end))
	| "\($t.n).\($v).\(.)\t\($t.urls[$v]).\(.)"' "$work/todo" >"$work/ask"
fetch "$work/ask"

# Every body on one line: NAME<TAB>its lines, separated by 0x1f.
find "$work/body" -type f -exec awk '
	FNR == 1 { if (n++) print ""; f = FILENAME; sub(/.*\//, "", f); printf "%s\t%s", f, $0; next }
	{ printf "\037%s", $0 }
	END { if (n) print "" }' {} + >"$work/bodies"

# What the previous index had: only archives in it can be known to have no
# .deps.
if [ -n "$previous" ] && [ -f "$previous/$platform.jsonl" ]; then
	tail -n +2 "$previous/$platform.jsonl" | jq -r '.archives[] | .hash // empty | .[:16]' >"$work/before"
else
	: >"$work/before"
fi

# {path: {archive: {set: entry or null, files} or {drop} or {keep}}}
jq -cn --slurpfile todo "$work/todo" --rawfile status "$work/status" \
	--rawfile bodies "$work/bodies" --rawfile before "$work/before" \
	--argjson with_lists $with_lists '
	def lines: split("\u001f");
	def digest: select(test("^([0-9a-fA-F]{128}|[0-9a-fA-F]{64})$")) | ascii_downcase;
	def words: [splits("\\s+") | select(. != "")];
	($before | split("\n") | map({(.): 1}) | add) as $before
	| (reduce ($status | split("\n")[] | select(. != "") | split("\t")) as $s ({}; .[$s[0]] = $s[1])) as $status
	| (reduce ($bodies | split("\n")[] | select(. != "")) as $b ({};
		($b | index("\t")) as $at | .[$b[:$at]] = $b[$at + 1:])) as $body
	| reduce $todo[] as $t ({};
		(if $status["\($t.n).0.hash"] == "200" then 0 elif $status["\($t.n).1.hash"] == "200" then 1 else null end) as $v
		| def got($what): "\($t.n).\($v).\($what)" as $name
			| if $status[$name] == "200" then $body[$name] // "" else null end;
		(if $v == null then null else
			($t.names[$v]) as $name
			| (got("hash") | lines) as $l
			| {name: ($l | join(" ") | words | (.[1] // "") | ltrimstr("*") | if endswith(".zpa") then . else $name end),
				hash: (first(($l[] | select(contains($name)), $l[]) | words[] | digest) // null)}
			| .size = ((got("size") // "" | lines | map(capture("^\\s*(?<k>down|install)\\s*:\\s*(?<v>[0-9]+)\\s*$") | {(.k): (.v | tonumber)}) | add // {})
				| if .down and .install then [.down, .install] else null end)
			| .deps = ((got("deps") // "" | gsub("\u001f"; "\n") | try fromjson catch null)
				| if type == "object" then {provides, requires} | with_entries(select(.value != null)) else null end)
			end) as $new
		| (if $v == null then null else $status["\($t.n).\($v).deps"] end) as $deps
		| (if $with_lists and $v != null then got("files") else null end) as $files
		| .[$t.path][$t.key] =
			if $t.have == null and $status["\($t.n).0.hash"] == "404" and $status["\($t.n).1.hash"] == "404" then {set: null}
			elif $new != null and $new.hash and $new.size and ($files != null or ($with_lists | not)) and ($new.deps or $deps == "404") then
				# The deltas that lead to it (Zoi 1.44) are not asked for here.
				{set: (($new | with_entries(select(.value != null)))
						+ (if $t.have.deltas and $t.have.hash == $new.hash then {deltas: $t.have.deltas} else {} end)),
					no_deps: ($new.deps == null and $before[$new.hash[:16]] == 1),
					full: $t.full,
					files: (if $files == null then null else $files | lines | map(gsub("^\\s+|\\s+$"; "") | select(. != "")) end)}
			elif $t.list_only and ($new.hash == null or $new.hash == $t.have.hash) then {keep: true}
			else {drop: true} end)' >"$work/answers"

# ── The index and its file lists ──

# Lines without news stay as Zoi wrote them, byte for byte.
{
	head -n 1 "$index"
	tail -n +2 "$index" | jq -rR --slurpfile answers "$work/answers" '
		. as $raw | fromjson | . as $line
		| ($answers[0][.path] // {}) as $new
		| reduce ($new | to_entries[]) as $e (.;
			if $e.value.drop then del(.archives[$e.key])
			elif $e.value.keep then .
			else .archives[$e.key] = $e.value.set end)
		| if . == $line then $raw
			else .archives |= (to_entries | sort_by(.key) | from_entries) | tojson end'
} >"$work/index.jsonl"
[ "$(wc -l <"$work/index.jsonl")" -eq "$(wc -l <"$index")" ]

if $with_lists; then
	jq -c --slurpfile answers "$work/answers" --slurpfile index "$work/index.jsonl" '
		. as $before
		| ($index | map(select(.path) | {(.path): .package}) | add) as $packages
		| ($answers[0] | map_values(with_entries(select(.value.files != null))) | map_values(select(length > 0))) as $new
		| def merged($path): reduce ($new[$path] | to_entries[]) as $e (.;
			(if .version == $e.value.full then . else .version = $e.value.full | .files = {} end)
			| .files[$e.key] = $e.value.files) | .files |= (to_entries | sort_by(.key) | from_entries);
		(.packages | map({(.path): 1}) | add // {}) as $have
		| .packages |= map(.path as $p | if $new[$p] then merged($p) else . end)
		| .packages += [$new | keys[] | select($have[.] | not) | . as $path | $packages[$path] as $p
			| {path: $path, name: $p.name, repo: ($p.repo // ""), version: null}
				+ (if ($p.sub_packages // []) | length > 0 then {main_sub: ($p.main_subs[0]? // "main")} else {} end)
				+ {files: {}} | merged($path)]
		| if . == $before then empty else . end' "$work/lists.json" >"$work/lists.new"
	if [ -s "$work/lists.new" ]; then
		zstd -q -15 "$work/lists.new" -o "$work/lists.zst"
		sum=$(sha512sum "$work/lists.zst" | cut -d ' ' -f 1)
		short=$(printf %.16s "$sum")
		name=$platform-$short.files.json.zst
		{
			head -n 1 "$work/index.jsonl" | jq -c --arg url "$public/zoi-index/$short/$name" \
				--arg sum "$sum" --argjson size "$(wc -c <"$work/lists.zst")" \
				'.filelists = {url: $url, sha512: $sum, size: $size}'
			tail -n +2 "$work/index.jsonl"
		} >"$work/index.new"
		mv "$work/index.new" "$work/index.jsonl"
		if [ -n "$lists" ]; then rm -f "$lists"; fi
		cp "$work/lists.zst" "$lists_dir/$name"
	fi
fi

# Hashes no longer in the index go.
{
	cat "$work/no-deps"
	jq -r '.[][] | select(.no_deps) | .set.hash[:16]' "$work/answers"
} | sort -u >"$work/no-deps.all"
tail -n +2 "$work/index.jsonl" | jq -r '.archives[] | select(. != null and .deps == null) | .hash // empty | .[:16]' | sort -u >"$work/no-deps.used"
comm -12 "$work/no-deps.all" "$work/no-deps.used" >"$work/no-deps.new"
if [ -s "$work/no-deps.new" ]; then cp "$work/no-deps.new" "$no_deps"; else rm -f "$no_deps"; fi
cp "$work/index.jsonl" "$index"

jq -r --arg p "$platform" '[.[][]] | "Index of \($p): \(map(select(.set)) | length) completed, \(map(select(has("set") and .set == null)) | length) not published yet, \(map(select(.drop)) | length) left out, \(map(select(.keep)) | length) without a file list"' "$work/answers"
