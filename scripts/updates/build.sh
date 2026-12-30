#!/usr/bin/env bash
# Builds and tests what a merge request of updates.py changes, and a few of
# the packages that use it. Publishes nothing and signs nothing.
#
# Runs upstream's new code, so ci.yml starts it in a process namespace of its
# own with an empty environment, in a clone made without credentials.
#
# Usage: build.sh BASE   (the commit of main the merge request starts from)
set -euo pipefail

BASE=$1
cd "$(dirname "$0")/../.."
OUT=$(mktemp -d)
FAILED=()

mapfile -t CHANGED < <(git diff --name-only --diff-filter=AM "$BASE" HEAD -- '*.pkg.lua')
if [ ${#CHANGED[@]} -eq 0 ]; then
	echo "No recipe changed."
	exit 0
fi

git config --system --add safe.directory '*'
zoi --version
# Full history: --pure builds look up a package's last published build in it.
zoi sync --full-history
zoi reg check

# The registry as after the merge, for what depends on the changed recipes.
REGISTRY=/var/lib/zoi/pkgs/db/zoidberg
for FILE in "${CHANGED[@]}"; do
	install -D -m 644 "$FILE" "$REGISTRY/$FILE"
done
rm -f "$REGISTRY.db"
zoi --offline sync

command -v python3 >/dev/null || zoi install @core/python --scope system --yes --keep-siblings
python3 -I scripts/updates/updates.py plan "${CHANGED[@]}" >"$OUT/plan"
cat "$OUT/plan"

# build HOW RECIPE DIRECTORY: `pure` in a clean sysroot, which gets published
# packages only; `with` in a sandbox with this container's programs, among
# them the new packages installed below.
build() {
	local how=$1 recipe=$2 dir=$3
	# As in the build jobs: REQUIRE finds the shared modules beside the recipe.
	if grep -q REQUIRE "$recipe" && [ ! -e "$(dirname "$recipe")/lua-utils" ]; then
		cp -r lua-utils "$(dirname "$recipe")/lua-utils"
	fi
	mkdir -p "$dir"
	if [ "$how" = pure ]; then
		# As in the build jobs: Zoi marks the sysroot with an /etc/os-release.
		zoi package build "$recipe" --pure --overwrite=/etc/os-release --test --yes -o "$dir"
	else
		zoi package build "$recipe" --method bwrap --install-deps --test --yes -o "$dir"
	fi </dev/null | sed '/^  Included fetch: /d'
}

# What programs built against the published build would miss.
abi() {
	local recipe=$1 dir=$2 json name id old archive file
	json=$(zoi package inspect "$recipe" --json)
	name=$(jq -r .name <<<"$json")
	id=$(jq -r '(.repo | gsub("/"; ".")) + "." + .name' <<<"$json")
	old=$(git show "$BASE:$recipe" >"$OUT/old.pkg.lua" \
		&& sed -n 's/.*ZOI\.VERSION or "\([^"]*\)".*/\1/p' "$OUT/old.pkg.lua" | head -n 1)
	old="$old-$(sed -n 's/^[[:space:]]*revision = "\([0-9]*\)".*/\1/p' "$OUT/old.pkg.lua" | head -n 1)"
	for archive in "$dir/$name"-*.zpa; do
		case "$archive" in *.debug.zpa) continue ;; esac
		# name-VERSION-REVISION-linux-amd64[.sub].zpa
		file="$name-$old-linux-${archive##*-linux-}"
		if curl -fsSL -o "$OUT/old.zpa" "https://gitlab.com/api/v4/projects/71125308/packages/generic/$id/$old/$file"; then
			zoi package abi-diff "$OUT/old.zpa" "$archive" \
				|| echo "^ Rebuild what uses these: bump the revision of its recipe after this one is published."
		else
			echo "No published $file to compare with."
		fi
	done
}

N=0
# The lists are on descriptors of their own: a build may read its input.
while read -r KIND HOW RECIPE <&3; do
	case "$KIND" in
	package)
		N=$((N + 1))
		echo "── $RECIPE"
		if ! build "$HOW" "$RECIPE" "$OUT/$N"; then
			FAILED+=("$RECIPE")
			continue
		fi
		abi "$RECIPE" "$OUT/$N" || echo "abi-diff failed, continuing."
		sh scripts/lint-archives.sh "$RECIPE" $(find "$OUT/$N" -name '*.zpa' ! -name '*.debug.zpa') \
			|| FAILED+=("$RECIPE (lint)")
		# For the packages after it. A failure shows in those that need it.
		while read -r ARCHIVE <&4; do
			zoi package install "$ARCHIVE" --scope system --yes </dev/null || FAILED+=("installing ${ARCHIVE##*/}")
		done 4< <(find "$OUT/$N" -name '*.zpa' ! -name '*.debug.zpa' | sort)
		;;
	dependent)
		if [ ${#FAILED[@]} -gt 0 ]; then
			echo "── $RECIPE: not tried, as something before it failed"
		elif [ "$SECONDS" -gt 2700 ]; then
			echo "── $RECIPE: not tried, 45 minutes are over"
		else
			echo "── $RECIPE, which uses it"
			build "$HOW" "$RECIPE" "$OUT/dependent" || FAILED+=("$RECIPE (dependent)")
			rm -rf "$OUT/dependent"
		fi
		;;
	later) echo "── $RECIPE: not built here (BUILD_ALL=1 on a run by hand builds all)" ;;
	skipped) echo "── $RECIPE more dependents are not tested here" ;;
	esac
done 3<"$OUT/plan"

if [ ${#FAILED[@]} -gt 0 ]; then
	echo
	echo "Failed:"
	printf '  %s\n' "${FAILED[@]}"
	exit 1
fi
