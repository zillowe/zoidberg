#!/bin/sh
# Updates index/appstream/catalog.json: the registry's AppStream catalog, which
# GNOME Software and KDE Discover show its applications (fonts, codecs,
# add-ons...) from, installing them through PackageKit (zoid).
#
# Usage: appstream-catalog.sh   (in the registry's root, after
#                                registry-index.sh updated index/)
#
# scripts/appstream-catalog.py composes the catalog with `appstreamcli
# compose` from every published linux-amd64 archive shipping MetaInfo or
# desktop entries (the index's file lists say which), completed with what the
# recipes say (title, long_description, screenshots, categories...), reusing
# the previous catalog's components for archives and recipes that did not
# change. It ends with a list of the applications that lack an icon, a
# summary, a description, a category or a screenshot. Each component's
# <pkgname> is the package (name, or name:sub for a sub-package's archive)
# as zoid names it.
#
# The catalog and its icons stay out of the Git tree: they are uploaded as
# generic package zoi-appstream/<digest>/<file>, and index/appstream/catalog.json
# names them with their SHA-512 and size. It is in the tree, so the
# registry's signature (signed commits, the .zrepo snapshot) covers it, and
# `zoi sync` checks the files against it before installing them under
# /var/lib/swcatalog. Old uploads are pruned.
#
# Needs CI_JOB_TOKEN to upload; without it nothing changes. On any failure
# index/appstream/ is left as it was.
set -eu

origin=${ZOI_APPSTREAM_ORIGIN:-zoidberg}
platform=${ZOI_APPSTREAM_PLATFORM:-linux-amd64}
api=${CI_API_V4_URL:-https://gitlab.com/api/v4}/projects/${CI_PROJECT_ID:-71125308}/packages
public=${ZOIDBERG_PACKAGES_API:-https://gitlab.com/api/v4/projects/71125308/packages/generic}
keep=${ZOI_APPSTREAM_KEEP:-10}
here=$(cd "$(dirname "$0")" && pwd)

if [ -z "${CI_JOB_TOKEN:-}" ]; then
	echo "AppStream catalog: no CI_JOB_TOKEN to upload it, skipping"
	exit 0
fi
if [ ! -f "index/$platform.jsonl" ]; then
	echo "AppStream catalog: no index/$platform.jsonl, skipping"
	exit 0
fi

# The tools: appstreamcli with its compose add-on, Python, zstd.
if ! appstreamcli compose --help >/dev/null 2>&1; then
	zoi install @main/appstream:compose --scope system --yes >/dev/null 2>&1 ||
		zoi install @main/appstream:main @main/appstream:compose --scope system --yes ||
		true
fi
if ! appstreamcli compose --help >/dev/null 2>&1; then
	echo "AppStream catalog: appstreamcli compose is unavailable, skipping"
	exit 0
fi
# Its worker for pictures needs libvips with JPEG XL. It starts only with that,
# and then says that it is of no use by itself.
worker_starts() { /usr/lib/ascompose/asc-mediaworker 2>&1 | grep -qF 'not useful on its own'; }
worker_starts || zoi install @main/libvips:jxl --scope system --yes || true
if ! worker_starts; then
	echo "AppStream catalog: compose's media worker does not start, skipping"
	/usr/lib/ascompose/asc-mediaworker || true
	exit 0
fi
command -v python3 >/dev/null 2>&1 ||
	zoi install @core/python --scope system --yes >/dev/null 2>&1 || true
command -v zstd >/dev/null 2>&1 ||
	zoi install @core/zstd --scope system --yes >/dev/null 2>&1 || true
for tool in python3 zstd tar; do
	if ! command -v "$tool" >/dev/null 2>&1; then
		echo "AppStream catalog: $tool is unavailable, skipping"
		exit 0
	fi
done

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT

python3 -I "$here/appstream-catalog.py" \
	--origin "$origin" \
	--platform "$platform" \
	--public "$public" \
	--out "$out" \
	--url-template "$public/zoi-appstream/{digest}/{file}" \
	--jobs "${ZOI_APPSTREAM_JOBS:-4}" || {
	echo "AppStream catalog: composing failed; keeping the previous one"
	exit 0
}
if [ ! -f "$out/catalog.json" ]; then
	echo "AppStream catalog: nothing to publish"
	exit 0
fi

# Upload what the new pointer names (an unchanged file has the same name and
# is already there).
for f in "$out"/*.xml.gz "$out"/*.tar.gz; do
	[ -f "$f" ] || continue
	name=$(basename "$f")
	digest=${name%.*.gz}
	digest=${digest##*-}
	if curl -sf -o /dev/null "$public/zoi-appstream/$digest/$name"; then
		continue
	fi
	echo "Uploading $name..."
	if ! curl -sS --fail --retry 5 --header "JOB-TOKEN: $CI_JOB_TOKEN" \
		--upload-file "$f" "$api/generic/zoi-appstream/$digest/$name"; then
		echo "AppStream catalog: uploading $name failed; keeping the previous one"
		exit 0
	fi
done

mkdir -p index/appstream
cp "$out/catalog.json" index/appstream/catalog.json

# Old uploads: keep the newest $keep versions (a client that synced an
# older pointer fetches its files within a sync interval), never the ones
# the pointer names now.
named=$(jq -r '.catalog.url, (.icons.url // empty)' index/appstream/catalog.json |
	sed 's|.*/zoi-appstream/\([^/]*\)/.*|\1|')
versions=$(curl -sf --header "JOB-TOKEN: $CI_JOB_TOKEN" \
	"$api?package_name=zoi-appstream&package_type=generic&per_page=100&sort=desc&order_by=created_at" || echo "[]")
echo "$versions" | jq -r '.[] | "\(.id) \(.version)"' | tail -n +$((keep + 1)) |
	while read -r id version; do
		if printf '%s\n' "$named" | grep -qxF "$version"; then continue; fi
		echo "Pruning AppStream upload $version..."
		curl -s --request DELETE --header "JOB-TOKEN: $CI_JOB_TOKEN" \
			"$api/$id" >/dev/null || true
	done

echo "AppStream catalog: $(jq '.components' index/appstream/catalog.json) component(s)"
exit 0
