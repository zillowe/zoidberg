#!/usr/bin/env bash
# One-off: copy every published package to the names Zoi uses since builds
# carry their revision, `{id}/{full_version}/{name}-{full_version}-…`, where
# the full version is `[epoch_]version-revision`.
#
# Additive and safe to repeat: the old `{id}/{version}/…` files stay for
# older Zoi, and a package whose full version is already published is
# skipped. `.hash` files name their archive, so they are rewritten; deltas
# are left out (new builds publish them under the new names).
#
# Needs: zoi, jq, curl, PROJECT_ACCESS_TOKEN (read and write packages).
# Optional: JOBS (parallel packages, default 4), DRY_RUN=1.

set -euo pipefail

API="${CI_API_V4_URL:-https://gitlab.com/api/v4}/projects/${CI_PROJECT_ID:-71125308}"
AUTH="PRIVATE-TOKEN: ${PROJECT_ACCESS_TOKEN:?PROJECT_ACCESS_TOKEN is required}"
JOBS="${JOBS:-4}"
export API AUTH DRY_RUN="${DRY_RUN:-0}"

migrate_one() {
    local pkg_file=$1 json name repo version epoch revision id full
    json=$(zoi package inspect "$pkg_file" --json 2>/dev/null) || {
        echo "skip $pkg_file: inspect failed"
        return 0
    }
    name=$(jq -r '.name' <<<"$json")
    repo=$(jq -r '.repo // ""' <<<"$json")
    version=$(jq -r '.version' <<<"$json")
    epoch=$(jq -r '.epoch // 0' <<<"$json")
    revision=$(jq -r '.revision // "1"' <<<"$json")
    [ -n "$revision" ] || revision=1
    if [ -z "$repo" ] || [ "$repo" = "null" ]; then
        id="$name"
    else
        id="${repo//\//.}.$name"
    fi
    full="$version-$revision"
    [ "$epoch" -gt 0 ] && full="${epoch}_$full"

    local packages old_id
    packages=$(curl -sSf --retry 5 --header "$AUTH" \
        "$API/packages?package_type=generic&package_name=$id&per_page=100") || {
        echo "skip $id: package lookup failed"
        return 0
    }
    if jq -e --arg n "$id" --arg v "$full" \
        'any(.[]; .name == $n and .version == $v)' <<<"$packages" >/dev/null; then
        echo "done $id $full: already published"
        return 0
    fi
    old_id=$(jq -r --arg n "$id" --arg v "$version" \
        'first(.[] | select(.name == $n and .version == $v) | .id) // empty' \
        <<<"$packages")
    if [ -z "$old_id" ]; then
        echo "skip $id $version: not published"
        return 0
    fi

    # Every file name of the old version, once (GitLab keeps re-uploads under
    # the same name and serves the newest).
    local files page batch
    files=""
    for page in $(seq 1 20); do
        batch=$(curl -sSf --retry 5 --header "$AUTH" \
            "$API/packages/$old_id/package_files?per_page=100&page=$page" |
            jq -r '.[].file_name') || break
        [ -n "$batch" ] || break
        files+="$batch"$'\n'
    done
    files=$(sort -u <<<"$files" | sed '/^$/d')

    local tmp count=0 f new
    tmp=$(mktemp -d)
    for f in $files; do
        case "$f" in
            *.zdelta | *.zdelta.*) continue ;;
            "$name-$version-"* | "$name-$version."*) ;;
            *) continue ;;
        esac
        new="$name-$full${f#"$name-$version"}"
        if [ "$DRY_RUN" = 1 ]; then
            echo "  $id: $version/$f -> $full/$new"
            continue
        fi
        curl -sSfL --retry 5 --header "$AUTH" -o "$tmp/file" \
            "$API/packages/generic/$id/$version/$f"
        if [[ "$f" == *.hash ]]; then
            sed -i "s/  $(printf '%s' "${f%.hash}" | sed 's/[.[\*^$/]/\\&/g')\$/  ${new%.hash}/" "$tmp/file"
        fi
        curl -sSf --retry 5 --header "$AUTH" --upload-file "$tmp/file" \
            "$API/packages/generic/$id/$full/$new" >/dev/null
        rm -f "$tmp/file"
        count=$((count + 1))
    done
    rm -rf "$tmp"
    echo "done $id $version -> $full: $count file(s)"
}
export -f migrate_one

git ls-files '*.pkg.lua' | xargs -P "$JOBS" -I{} bash -c 'migrate_one "$1"' _ {}
