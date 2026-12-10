#!/bin/sh
# Renders the manual pages in a built package archive to HTML, for the
# website's man page viewer.
#
# Usage: render-man.sh <archive.zpa> <out.man.json.gz>
#
# Writes nothing when the archive has no manual pages. The output is gzipped
# JSON:
#   { "pages": { "ls.1": "<html fragment>", ... },
#     "sources": { "ls.1": "<roff>", ... },
#     "aliases": { "dir.1": "ls.1", ... } }
# "sources" are the pages as man(7) with includes resolved (mandoc -T man),
# for `zoi man` to show in the system's man viewer.
# Only English pages (share/man/man<section>/) are rendered. mandoc turns
# references such as ls(1) into links to the viewer.
set -eu

zpa=$1
out=$2
# Absolute: the pages are rendered from inside a temporary man tree.
case $zpa in /*) ;; *) zpa="$PWD/$zpa" ;; esac
case $out in /*) ;; *) out="$PWD/$out" ;; esac
link_format='/zds/zoidberg/man?page=%N.%S'

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Member names may or may not start with ./, hence --no-anchored.
zstd -dc "$zpa" | tar -x -C "$work" --no-anchored manifest.json
[ -f "$work/manifest.json" ] || { echo "no manifest.json in $zpa" >&2; exit 1; }

# One scope is enough: every scope stages the same pages. System scope when
# the package has it, otherwise the first.
jq -c '
  .mappings | to_entries | map(.value.scopes | (.system // (to_entries[0].value // {})))
  | {
      files: [.[].files // [] | .[] | select(.dest | test("/share/man/man[^/]+/[^/]+$"))],
      links: [.[].symlinks // [] | .[] | select(.link | test("/share/man/man[^/]+/[^/]+$"))]
    }
' "$work/manifest.json" > "$work/man.json"

if [ "$(jq '.files | length' "$work/man.json")" -eq 0 ]; then
	exit 0
fi

# The pool entries holding the pages.
jq -r '.files[].hash | "pool/" + .' "$work/man.json" | sort -u > "$work/members"
zstd -dc "$zpa" | tar -x -C "$work" --no-anchored -T "$work/members"

# A man tree as installed: man<section>/<file>, plus the symlinked pages.
tree="$work/man"
jq -r '.files[] | [.hash, (.dest | capture("/share/man/(?<p>man[^/]+/[^/]+)$").p)] | @tsv' \
	"$work/man.json" | while IFS="$(printf '\t')" read -r hash path; do
	mkdir -p "$tree/${path%/*}"
	cp "$work/pool/$hash" "$tree/$path"
done
jq -r '.links[] | [(.link | capture("/share/man/(?<p>man[^/]+/[^/]+)$").p), .target] | @tsv' \
	"$work/man.json" | while IFS="$(printf '\t')" read -r path target; do
	mkdir -p "$tree/${path%/*}"
	# An absolute target points into the installed man tree; make it
	# relative to this one.
	case $target in */share/man/man*/*) target="../${target##*/share/man/}" ;; esac
	ln -sf "$target" "$tree/$path"
done

# ls.1.gz -> ls.1
page_name() {
	n=${1##*/}
	case $n in *.gz | *.bz2 | *.xz | *.zst) n=${n%.*} ;; esac
	printf '%s' "$n"
}

html="$work/html"
src="$work/src"
mkdir -p "$html" "$src"
printf '{}' > "$work/aliases.json"
cd "$tree"
for f in man*/*; do
	name=$(page_name "$f")
	if [ -L "$f" ]; then
		# A link to another page is an alias, when that page is here.
		target=$(readlink "$f")
		case $target in /*) target_path=$target ;; *) target_path="${f%/*}/$target" ;; esac
		if [ -e "$target_path" ]; then
			target_name=$(page_name "$target_path")
			jq --arg a "$name" --arg t "$target_name" '.[$a] = $t' \
				"$work/aliases.json" > "$work/aliases.tmp"
			mv "$work/aliases.tmp" "$work/aliases.json"
		fi
		continue
	fi
	# A page that only includes another (.so) renders as that page.
	mandoc -T html -O fragment,man="$link_format" "$f" > "$html/$name.html" 2>/dev/null ||
		rm -f "$html/$name.html"
	mandoc -T man "$f" > "$src/$name" 2>/dev/null || rm -f "$src/$name"
done

for f in "$src"/*; do
	[ -e "$f" ] || continue
	jq -Rs --arg n "${f##*/}" '{($n): .}' "$f"
done | jq -s 'add // {}' > "$work/sources.json"

for f in "$html"/*.html; do
	[ -e "$f" ] || continue
	name=${f##*/}
	jq -Rs --arg n "${name%.html}" '{($n): .}' "$f"
done | jq -s --slurpfile aliases "$work/aliases.json" \
	--slurpfile sources "$work/sources.json" \
	'{ pages: (add // {}), sources: $sources[0], aliases: $aliases[0] }' |
	gzip -9n > "$out"
