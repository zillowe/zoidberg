#!/usr/bin/env bash
# Lints published archives with a pinned Zoi release: one job of the sweep.
# Reads .lint/plan.tsv (made by plan.py) and writes lint-JOB.jsonl, a line per
# archive: its findings, or why it was not checked. Publishes nothing and
# needs no secrets.
set -euo pipefail

JOB=${CI_NODE_INDEX:-1}
LIMIT=${LIMIT:-2700}
# The signed SHA512SUMS of Prod-Release-1.40.1, checked against zillowe-main
# (B2DF6A70FAEBAF2F43D9D68B79590A44041642E9), lists this digest.
ZOI_URL=https://gitlab.com/zillowe/zillwen/zusty/zoi/-/releases/Prod-Release-1.40.1/downloads/zoi-linux-amd64.tar.zst
ZOI_SHA512=96c69a02a975cb08a12280e400b6a9f3b48b1cc085f6ba334787252aa1903dc5e32615a55d551d44cc19104efca2d8ea8c0abaf537613a8b8b4fd1999201ca66
export API=https://gitlab.com/api/v4/projects/71125308/packages/generic

W=$(mktemp -d); export W
export ROOT=$PWD OUT=$W/out
mkdir -p "$W/zoi" "$OUT"
curl -fsSL --retry 5 --retry-all-errors -o "$W/zoi.tar.zst" "$ZOI_URL"
echo "$ZOI_SHA512  $W/zoi.tar.zst" | sha512sum -c -
zstd -dqc "$W/zoi.tar.zst" | tar -xf - -C "$W/zoi"
ZOI=$(find "$W/zoi" -type f -name 'zoi*' -perm -u+x | head -n 1); export ZOI
"$ZOI" --version

# Not about the archives themselves: a recipe's sources and version, and
# dependencies, which need a synced registry that matches the archives.
export IGNORE=source-invalid,source-advice,version-prerelease,deps-unresolved,deps-undeclared,deps-unused

perl -MJSON::PP -e 1 # .lint/extra.pl needs it
START=$SECONDS
END=$(($(date +%s) + LIMIT)); export END

check() {
	local n=$1 group=$2 package=$3 sub=$4 url=$5 sha=$6 recipe=$9
	local f=$W/$n.zpa rc=0 error="" args=() extra="" missed=""
	[ "$sub" != - ] || sub=""
	if [ "$(date +%s)" -ge "$END" ]; then
		error="out of time"
	elif [ "$sha" = - ] && ! sha=$(curl -fsSL --retry 3 --max-time 60 "$API/$url.hash" 2>"$f.err" | grep -oE '^[0-9a-f]{128}'); then
		sha="" error="not published: $(tail -n 1 "$f.err")"
	elif ! curl -fsSL --retry 6 --retry-all-errors --max-time 600 -o "$f" "$API/$url" 2>"$f.err"; then
		error="download: $(tail -n 1 "$f.err")"
	elif ! echo "$sha  $f" | sha512sum -c --quiet - >/dev/null 2>&1; then
		error="the archive is not the one in the index"
	else
		[ "$recipe" = - ] || args=(--recipe "$ROOT/$recipe")
		"$ZOI" --offline package lint --json --ignore "$IGNORE" "${args[@]}" "$f" >"$f.json" 2>"$f.err" || rc=$?
		# 1 also means "has errors": the report decides.
		if ! jq -e --arg f "$f" '.[$f] | type == "array"' "$f.json" >/dev/null 2>&1; then
			error="lint ended with $rc: $(tail -n 2 "$f.err" | tr '\n' ' ')"
		fi
	fi
	if [ -z "$error" ]; then
		mkdir "$f.d"
		extra=$(zstd -dqc "$f" | tar --no-same-owner -xf - -C "$f.d" 2>"$f.err" && perl "$ROOT/.lint/extra.pl" "$f.d" 2>"$f.err") ||
			{ extra='{"findings":[],"setuid":[]}'; missed="extra checks: $(tail -n 1 "$f.err")"; echo "$missed: $url"; }
		chmod -R u+rwX "$f.d" && rm -rf "$f.d"
	fi
	if [ -n "$error" ]; then
		echo "NOT CHECKED $url: $error"
		jq -nc --arg g "$group" --arg p "$package" --arg s "$sub" --arg a "${url##*/}" --arg h "$sha" --arg e "$error" \
			'{group:$g,package:$p,sub:$s,archive:$a,sha512:$h,error:$e}' >"$OUT/$n"
	else
		jq -c --argjson x "$extra" --arg m "$missed" --arg f "$f" --arg g "$group" --arg p "$package" --arg s "$sub" --arg a "${url##*/}" --arg h "$sha" \
			'{group:$g,package:$p,sub:$s,archive:$a,sha512:$h,findings:(.[$f] + $x.findings),setuid:$x.setuid} + (if $m == "" then {} else {missed:$m} end)' "$f.json" >"$OUT/$n"
	fi
	rm -f "$f" "$f.json" "$f.err"
}
export -f check

awk -F'\t' -v job="$JOB" '$1 == job { $1 = NR; print }' OFS='\t' .lint/plan.tsv >"$W/mine"
run() { tr '\t\n' '\0\0' | xargs -0 -r -n 9 -P "$1" bash -c 'check "$@"' _; }
# The Beta set first: a time limit only cuts the rest. Lint holds a whole
# archive in memory, so large ones go one at a time.
for group in beta rest; do
	awk -F'\t' -v g="$group" '$2 == g && $8 > 500000000' "$W/mine" | run 1
	awk -F'\t' -v g="$group" '$2 == g && $8 <= 500000000 && $6 != "-"' "$W/mine" | run 4
	# Of these the index does not know the size.
	awk -F'\t' -v g="$group" '$2 == g && $6 == "-"' "$W/mine" | run 2
	echo "$group done after $((SECONDS - START)) s"
done

# The recipes' sources, to know what would stop if source-invalid did.
recipe() {
	"$ZOI" --offline package lint --json --recipe "$1" 2>/dev/null | jq -ce --arg r "$1" '{recipe:$r,findings:[.[][]]}' ||
		jq -nc --arg r "$1" '{recipe:$r,error:true}'
}
export -f recipe
if [ "$JOB" = 1 ] && [ "$(date +%s)" -lt "$END" ]; then
	git ls-files '*.pkg.lua' | xargs -r -n 1 -P 2 bash -c 'recipe "$1"' _ >lint-recipes.jsonl
	echo "recipes read: $(wc -l <lint-recipes.jsonl), unreadable: $(grep -c '"error":true' lint-recipes.jsonl || true), after $((SECONDS - START)) s"
	jq -rs '[.[].findings[]?] | group_by(.level, .check)[] | "\(.[0].level)\t\(.[0].check)\t\(length)"' lint-recipes.jsonl
fi

find "$OUT" -type f -exec cat {} + >"lint-$JOB.jsonl"
awk -F'\t' '{ n++; d += $7; u += $8 } END { printf "%d archives, %.2f GB, %.2f GB unpacked", n, d / 1e9, u / 1e9 }' "$W/mine"
echo ", $((SECONDS - START)) s"
jq -rs '[.[].findings[]?] | group_by(.level, .check)[] | "\(.[0].level)\t\(.[0].check)\t\(length)"' "lint-$JOB.jsonl"
echo "extra checks missed: $(jq -rs 'map(select(.missed)) | length' "lint-$JOB.jsonl")"
echo "not checked: $(jq -rs 'map(select(.error)) | length' "lint-$JOB.jsonl")"
[ "$(wc -l <"lint-$JOB.jsonl")" = "$(wc -l <"$W/mine")" ]
