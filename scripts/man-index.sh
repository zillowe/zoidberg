#!/bin/sh
# Updates man-index.json: the manual pages each package's published archives
# ship, for the website's man page viewer (which package owns ls(1)).
#
# Usage: man-index.sh   (in the registry's root, next to packages.json)
#
# Only packages whose version changed since the last run are looked up again,
# from their archives' .files lists. Packages with no published archive yet
# are left out and looked up on the next run.
#
# Format:
#   { "version": 1,
#     "packages": { "@core/acl": { "version": "2.4.0-5",
#                                  "subs": { "": ["acl.5", "chacl.1", ...] } } } }
# The sub-package key is "" for a package without sub-packages.
set -eu

api=${ZOIDBERG_PACKAGES_API:-https://gitlab.com/api/v4/projects/71125308/packages/generic}
platform=linux-amd64
index=man-index.json

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
[ -s "$index" ] || printf '{"version":1,"packages":{}}\n' > "$index"

# One line per archive whose package is new or changed, or was recorded
# without one of its archives:
# id, registry name, name, full version, version, sub-package ("-" for none).
jq -r --slurpfile idx "$index" '
  .packages | to_entries[] | .key as $id | .value as $p
  | ($id | ltrimstr("@") | split("/")) as $parts
  | $parts[-1] as $name
  | (($parts[:-1] | join(".")) + "." + $name) as $reg
  | ((if ($p.epoch // 0) > 0 then "\($p.epoch)_" else "" end)
     + $p.version + "-"
     + (if ($p.revision // "") == "" then "1" else $p.revision end)) as $full
  | (if ($p.sub_packages // []) | length > 0 then $p.sub_packages else ["-"] end) as $subs
  | $idx[0].packages[$id] as $old
  | select($old.version != $full or ($old.subs | keys) != ($subs | map(if . == "-" then "" else . end) | unique))
  | $subs[] as $sub
  | [$id, $reg, $name, $full, $p.version, $sub] | @tsv
' packages.json > "$work/stale"

echo "Man page index: $(wc -l < "$work/stale") archive(s) to look up"

# Prints "id<TAB>full<TAB>sub<TAB>page" for each page of one archive, or
# "id<TAB>full<TAB>sub<TAB>" when it has none; nothing when unpublished.
lookup() {
	id=$1 reg=$2 name=$3 full=$4 version=$5 sub=$6
	suffix=""
	[ "$sub" = "-" ] || suffix=".$sub"
	key=$sub
	[ "$sub" = "-" ] && key=""
	for v in "$full" "$version"; do
		if files=$(curl -sf --retry 3 "$api/$reg/$v/$name-$v-$platform$suffix.zpa.files"); then
			printf '%s\t%s\t%s\t\n' "$id" "$full" "$key"
			printf '%s\n' "$files" |
				sed -n 's|.*/share/man/man[^/]*/\([^/]*\)$|\1|p' |
				sed 's/\.\(gz\|bz2\|xz\|zst\)$//' |
				grep '\.' |
				sort -u |
				while read -r page; do
					printf '%s\t%s\t%s\t%s\n' "$id" "$full" "$key" "$page"
				done
			return 0
		fi
	done
}

i=0
while IFS="$(printf '\t')" read -r id reg name full version sub; do
	lookup "$id" "$reg" "$name" "$full" "$version" "$sub" > "$work/found.$i" &
	i=$((i + 1))
	# Eight lookups at a time.
	[ $((i % 8)) -eq 0 ] && wait
done < "$work/stale"
wait
cat "$work"/found.* 2>/dev/null > "$work/found" || : > "$work/found"

# Merge: the looked-up packages replace their entries, and packages no
# longer in the registry are dropped. A package only counts as looked up when
# every one of its archives was found: one that is still being uploaded is
# looked up again on the next run.
jq -Rn --slurpfile idx "$index" --slurpfile pkgs packages.json \
	--rawfile stale "$work/stale" '
  ([$stale | split("\n")[] | select(. != "") | split("\t")[0]]
   | group_by(.) | map({key: .[0], value: length}) | from_entries) as $archives
  | ([inputs | split("\t") | {id: .[0], full: .[1], sub: .[2], page: .[3]}]
   | group_by(.id)
   | map(select((map(.sub) | unique | length) == $archives[.[0].id]))
   | map({key: .[0].id, value: {
       version: .[0].full,
       subs: (group_by(.sub) | map({key: .[0].sub,
         value: (map(.page) | map(select(. != "")) | unique)}) | from_entries)
     }})
   | from_entries) as $new
  | {version: 1,
     packages: (($idx[0].packages + $new)
       | with_entries(select(.key as $k | $pkgs[0].packages | has($k)))
       | to_entries | sort_by(.key) | from_entries)}
' "$work/found" > "$work/index.json"
mv "$work/index.json" "$index"
echo "Man page index: $(jq '[.packages[].subs[] | length] | add // 0' "$index") page(s) in $(jq '.packages | length' "$index") package(s)"
