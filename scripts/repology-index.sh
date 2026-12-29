#!/bin/sh
# Writes index/repology.json: the packages Zoidberg has for linux-amd64, for
# https://repology.org, which compares the versions of many distributions.
# Repology reads it from the main branch, with a parser of its own.
#
# Usage: repology-index.sh   (in the registry's root, after index/ was updated;
#                             called by registry-index.sh)
#
# It is made from index/linux-amd64.jsonl: a JSON array with one package per
# line, sorted by path. Each has
#   name          its name, unique in this file, close to what others call it
#   version       upstream's version, without our own suffix (.parlex.3)
#   full_version  the version Zoi installs: [epoch_]version-revision
#   path          the recipe's directory; the recipe is PATH/NAME.pkg.lua,
#                 NAME being the last part of PATH
#   summary, website, license (an SPDX expression), maintainer
#   sources       the first address of each file it is built from
#
# A recipe is named after its directory, so core/python/six is only called
# "six", and there are four "tools". Directories that belong to the name are
# put before it (python-six, qt6-tools). The others only group recipes (kde,
# gnome, fonts). Two packages with the same name are an error: add the
# directory to `prefixes`, or the package to `names`.
#
# Left out: collections (no software of their own), templates, and
# zillowe/hello. On any failure the previous file is kept.
set -eu

index=index/linux-amd64.jsonl
out=index/repology.json
if [ ! -f "$index" ]; then
	echo "Repology: no $index, skipping"
	exit 0
fi
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

if ! tail -n +2 "$index" | jq -rn '
	# Directory: what goes before the names of the packages in it.
	{
		"akonadi": "akonadi", "alsa": "alsa", "coin-or": "coin-or",
		"cups": "cups", "docbook": "docbook", "fcitx5": "fcitx5",
		"ibus": "ibus", "kio": "kio", "libvirt": "libvirt",
		"linux": "linux", "lua51": "lua51",
		"networkmanager": "networkmanager", "parlex": "parlex",
		"perl": "perl", "plasma": "plasma", "python": "python",
		"qt5": "qt5", "qt6": "qt6", "ruby": "ruby", "spice": "spice",
		"tree-sitter": "tree-sitter", "virtualbox": "virtualbox",
		"wasi": "wasi"
	} as $prefixes
	# Packages the rule above does not name well.
	| {
		"core/alsa/sof-firmware": "sof-firmware",
		"extra/dkms/nouveau": "nouveau-dkms",
		"main/gstreamer/docs": "gst-docs"
	} as $names
	| [
		inputs
		| .package as $p
		| (.path | split("/")[:-1]) as $dirs
		| ($dirs | join("/")) as $path
		| select($p.type == "package" and $p.version != null)
		| select($path != "zillowe/hello")
		| (if ($dirs | length) > 2 then $prefixes[$dirs[-2]] else null end) as $prefix
		| {
			name: ($names[$path] //
				if $prefix == null or ($p.name | startswith($prefix + "-"))
				then $p.name else "\($prefix)-\($p.name)" end),
			version: ($p.version | sub("(\\.hardened[0-9]+)?\\.parlex\\.[0-9]+$"; "")),
			full_version: ((if ($p.epoch // 0) > 0 then "\($p.epoch)_" else "" end)
				+ $p.version + "-"
				+ (if ($p.revision // "") == "" then "1" else $p.revision end)),
			path: $path,
			summary: $p.description,
			website: $p.website,
			license: $p.license,
			maintainer: $p.maintainer.email,
			sources: [
				$p.sources[]?.url
				| if type == "array" then .[0] else . end
				| select(. != null and test("^https?://"))
			]
		}
	]
	| (group_by(.name) | map(select(length > 1) | map(.path) | join(", "))) as $same
	| if length == 0 then error("no packages")
	  elif ($same | length) > 0 then error("same name: " + ($same | join("; ")))
	  else sort_by(.path) | "[\n" + (map(tojson) | join(",\n")) + "\n]" end
' > "$tmp"; then
	echo "Repology: failed; keeping the previous $out"
	exit 1
fi
cat "$tmp" > "$out"
echo "Repology: $(jq length "$out") package(s)"
