unset CI_JOB_TOKEN CI_REGISTRY_PASSWORD CI_DEPENDENCY_PROXY_PASSWORD CI_DEPLOY_PASSWORD CI_REPOSITORY_URL
git config --system --add safe.directory '*'
# Zoi keeps the archives of pure builds' sysroots in /var/cache/zoi/archives;
# the cache, filled by the zoi-cache job, has to live inside the checkout.
mkdir -p "$CI_PROJECT_DIR/.zoi-cache/archives" /var/cache/zoi
rm -rf /var/cache/zoi/archives
ln -s "$CI_PROJECT_DIR/.zoi-cache/archives" /var/cache/zoi/archives
zoi --version
# PLAN_JOB (a planned build): the registry as this job has to see it.
if [ -n "${PLAN_JOB:-}" ]; then export PLAN_DIR="${TMPDIR:-/tmp}/zoi-plan-$CI_JOB_ID"; CI_API_V4_URL=http://127.0.0.1:8471/api/v4 sh scripts/staged/fast/job.sh view || exit $?; else zoi sync --full-history; fi
# ZOI_DEPS_AT (set by generate-child for a [rebuild] push): the registry
# as it was before the push, re-indexed offline from that tree.
if [ -n "${ZOI_DEPS_AT:-}" ] && [ -n "${ZOI_DEPS_REVERT:-}" ]; then R=/var/lib/zoi/pkgs/db/zoidberg; for F in $ZOI_DEPS_REVERT; do if git -C "$R" cat-file -e "$ZOI_DEPS_AT:$F" 2>/dev/null; then git -C "$R" checkout -q "$ZOI_DEPS_AT" -- "$F" || exit 1; else rm -f "$R/$F"; fi; done; rm -f "$R.db"; zoi --offline sync || exit 1; echo "Not published yet, so resolved as before this push ($ZOI_DEPS_AT): $ZOI_DEPS_REVERT"; fi
if [ -n "$GPG_PRIVATE_KEY" ]; then mkdir -p .gnupg; export GNUPGHOME="$(pwd)/.gnupg"; chmod 700 .gnupg; echo "allow-loopback-pinentry" > .gnupg/gpg-agent.conf; echo "pinentry-mode loopback" > .gnupg/gpg.conf; echo "$GPG_PRIVATE_KEY" | base32 -d | gpg --batch --pinentry-mode loopback --import; gpgconf --kill gpg-agent; GPG_KEY_ID=$(gpg --list-secret-keys --with-colons | grep "^sec" | cut -d: -f5 | head -n 1); echo "$GPG_KEY_ID" > gpg_key_id.txt; fi
# Zoi 1.30+ signs by itself from a key file instead of through gpg; the
# file stays outside the checkout, where build sandboxes cannot see it.
if [ -n "$GPG_PRIVATE_KEY" ]; then ZOI_KEY_DIR="${TMPDIR:-/tmp}/zoi-signing-$CI_JOB_ID"; mkdir -p "$ZOI_KEY_DIR"; chmod 700 "$ZOI_KEY_DIR"; (umask 077; echo "$GPG_PRIVATE_KEY" | base32 -d > "$ZOI_KEY_DIR/key.pgp"); fi
# The post-quantum key (ML-DSA-87+Ed448, zillowe-main-pq) has its own passphrase.
if [ -n "$ZOI_PQ_SIGNING_KEY" ]; then ZOI_KEY_DIR="${TMPDIR:-/tmp}/zoi-signing-$CI_JOB_ID"; mkdir -p "$ZOI_KEY_DIR"; chmod 700 "$ZOI_KEY_DIR"; (umask 077; echo "$ZOI_PQ_SIGNING_KEY" | base32 -d > "$ZOI_KEY_DIR/key-pq.pgp"); fi
unset GPG_PRIVATE_KEY ZOI_PQ_SIGNING_KEY
if [ -n "$ZOI_PQ_SIGNING_PASSWORD" ]; then export ZOI_PQ_SIGNING_PASSWORD=$(echo "$ZOI_PQ_SIGNING_PASSWORD" | base32 -d); fi
if [ -n "$GPG_PASSWORD" ]; then export GPG_PASSWORD=$(echo "$GPG_PASSWORD" | base32 -d); fi

sed -i "s#https://gitlab.com/api/v4/#http://127.0.0.1:8471/api/v4/#" /var/lib/zoi/pkgs/db/zoidberg/repo.yaml
cp "$PKG_FILE" /tmp/zoi-chain/recipe
git show "$CI_COMMIT_SHA:.try/test.lua" >>"$PKG_FILE"
# A planned build that is published (a retry, a resumed run) is not made again.
mkdir -p built_packages
GPG_KEY_ID=$(cat gpg_key_id.txt 2>/dev/null || echo "")
# A Zoi with `zoi pgp generate` takes key files for --sign; an older one a gpg key ID.
ZOI_KEY_FILE="${TMPDIR:-/tmp}/zoi-signing-$CI_JOB_ID/key.pgp"
ZOI_PQ_KEY_FILE="${TMPDIR:-/tmp}/zoi-signing-$CI_JOB_ID/key-pq.pgp"
SIGN_KEY=""; if zoi pgp generate --help >/dev/null 2>&1 && [ -s "$ZOI_KEY_FILE" ]; then SIGN_KEY="$ZOI_KEY_FILE"; elif [ -n "$GPG_KEY_ID" ]; then SIGN_KEY="$GPG_KEY_ID"; fi
# Both signatures in one: older Zoi verifies the classical one, newer the post-quantum one.
if [ "$SIGN_KEY" = "$ZOI_KEY_FILE" ] && [ -s "$ZOI_PQ_KEY_FILE" ]; then SIGN_KEY="$ZOI_KEY_FILE,$ZOI_PQ_KEY_FILE#ZOI_PQ_SIGNING_PASSWORD"; fi
SIGN_ARG=""; [ -n "$SIGN_KEY" ] && SIGN_ARG="--sign $SIGN_KEY"
echo "Building $PKG_FILE for $ZOI_BUILD_PLATFORM..."
# Zoi lists every bundled file; vendored crates and Go modules run
# to tens of thousands of lines, past the 4 MiB job log limit,
# hiding the build error. pipefail keeps a failed build failing.
set -o pipefail
# --pure: the build, prepare() included, sees only @core/base:dev
# and its declared zoi: dependencies, in a sysroot. --keep-zsa
# keeps the source bundle it made, for publishing.
# A recipe with release channels (a versions table) gets one job per
# channel, which builds that channel's version.
OVERRIDE_ARG=""; if [ -n "${PKG_VERSION_OVERRIDE:-}" ]; then OVERRIDE_ARG="--version-override $PKG_VERSION_OVERRIDE"; fi
# A --pure build sees only the recipe's directory (Zoi up to 1.35.8), not the
# registry root: REQUIRE then finds the shared modules next to the recipe.
if grep -q "REQUIRE" "$PKG_FILE" && [ ! -e "$(dirname "$PKG_FILE")/lua-utils" ]; then cp -r lua-utils "$(dirname "$PKG_FILE")/lua-utils"; fi
# Packages not rebuilt yet still ship libtool .la files naming ones their
# dependencies no longer have, which stops libtool. Without any in the
# sysroot it links the libraries themselves, as on Arch Linux.
( while kill -0 $$; do rm -f /var/tmp/zoi-pure-*/usr/lib/lib*.la; sleep 1; done ) >/dev/null 2>&1 &
if [ -n "${PLAN_JOB:-}" ]; then
  # A download error before the recipe's own steps (GitLab answering 502)
  # passes: up to three more tries here, then GitLab retries the job
  # (exit code 75). A failed build (1) is not made again.
  for TRY in 1 2 3 4; do
    if zoi package build "$PKG_FILE" --pure $(grep -qxF "$PKG_FILE" /tmp/zoi-chain/untested || echo --test) --keep-zsa --platform "$ZOI_BUILD_PLATFORM" -o built_packages $SIGN_ARG $OVERRIDE_ARG 2>&1 | sed -u "/^  Included fetch: /d" | tee "$PLAN_DIR/build.log"; then break; fi
    sh "$PLAN_DIR/job.sh" network "$PLAN_DIR/build.log" || exit 1
    if [ "$TRY" = 4 ]; then echo "Still a download error."; exit 75; fi
    echo "That looks like a download error: trying again in $((TRY * 20)) s"; sleep "$((TRY * 20))"
  done
else
  zoi package build "$PKG_FILE" --pure $(grep -qxF "$PKG_FILE" /tmp/zoi-chain/untested || echo --test) --keep-zsa --platform "$ZOI_BUILD_PLATFORM" -o built_packages $SIGN_ARG $OVERRIDE_ARG | sed "/^  Included fetch: /d"
fi
PKG_JSON=$(zoi package inspect "$PKG_FILE" --json $OVERRIDE_ARG)
PKG_NAME=$(echo "$PKG_JSON" | jq -r ".name")
PKG_REPO=$(echo "$PKG_JSON" | jq -r ".repo")
# Packaging checks on the built archives (zoi package lint): reported,
# not blocking yet. The recipe's lint_ignore waives checks.
if zoi package lint --help >/dev/null 2>&1; then LINT_ZPAS=$(find built_packages -name "${PKG_NAME}-*.zpa" ! -name "*.debug.zpa"); if [ -n "$LINT_ZPAS" ]; then zoi package lint --recipe "$PKG_FILE" $LINT_ZPAS || echo "zoi package lint found errors (not blocking yet)"; fi; fi
if grep '^TRY-FAILED' "$PLAN_DIR/build.log"; then echo 'Built, but the tests above failed'; exit 1; fi
echo TRY-PASSED
