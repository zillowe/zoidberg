#!/bin/sh
# Checks the archives a build made (`zoi package lint`), before anything is
# published. Every finding is printed. These stop the build:
# - a finding of a check in $blocking below;
# - an archive lint did not check. Zoi 1.38 and 1.39 stopped before the first
#   one, and nobody noticed as long as that was only printed: this needs 1.40.
#
# A recipe can waive a check where the finding is meant to be, with the reason
# in a comment: lint_ignore = { "elf-execstack" }.
#
# Usage: lint-archives.sh RECIPE ARCHIVE...
# Exits with 43 to stop the build: GitLab builds again after a 1.
set -eu

# elf-rpath-build: a run path into the build directory, /tmp/zoi-build-...,
# which any user can create on a system to have a program load their library.
# source-invalid, an error too, is about the recipe, not what was built.
blocking="elf-rpath-build elf-execstack perm-world-writable"

recipe=$1
shift
report=$(mktemp)
trap 'rm -f "$report"' EXIT

# 1 also means that there are errors: the report decides.
status=0
zoi package lint --json --recipe "$recipe" "$@" >"$report" || status=$?

unchecked=0
for archive; do
	if ! jq -e --arg a "$archive" '.[$a] | type == "array"' "$report" >/dev/null 2>&1; then
		echo "zoi package lint did not check $archive"
		unchecked=1
	fi
done
if [ "$unchecked" = 1 ]; then
	echo "Not published: zoi package lint ended with $status."
	exit 43
fi

jq -r 'to_entries[] | .key as $of | if .value == [] then ":: \($of): no findings" else ":: \($of):",
	(.value[] | "  \(.level)[\(.check)] \(if (.sub_package // "") == "" then "" else ":\(.sub_package) " end)\(if .path then "\(.path): " else "" end)\(.message)") end' "$report"

stopping=$(jq -r --arg b "$blocking" '($b | split(" ")) as $b | .[][] | select(.check as $c | $b | index($c))
	| "  \(.check) \(.path // ""): \(.message)"' "$report" | sort -u)
if [ -n "$stopping" ]; then
	echo
	echo "Not published, because of these findings in $recipe:"
	echo "$stopping"
	exit 43
fi
