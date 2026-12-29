local version = ZOI.VERSION or "4.9.0"
local sh = REQUIRE("sh")
-- Repackaged upstream build (Zoidberg guidelines, 3.4) under a licence that
-- is not open source yet: Sentry's command-line interface, `sentry`, which
-- replaces the older sentry-cli.
--
-- FSL-1.1-Apache-2.0 (SPDX: FSL-1.1-ALv2) lets anyone use, change and redistribute it except in
-- a commercial product or service that competes with Sentry; a copy of the
-- licence has to come along. Each version becomes Apache-2.0 two years
-- after its release. So it may be built and published here, in extra.
--
-- Upstream's npm package, attached to the GitHub release: the program as
-- JavaScript bundles, made with esbuild in a pnpm workspace from generated
-- code and some fifty npm packages, which Zoidberg does not package. It
-- needs only Node.js, while the standalone binaries carry a Node.js of
-- their own (120 MB). The hash is the one in the release's .sigstore file,
-- npm's signed provenance (built by getsentry/toolkit's build.yml from
-- commit 9047c72a), and equals npm's `integrity`. Its one optional npm
-- dependency, SQLite as WebAssembly, is for Node.js without node:sqlite.
--
-- Upstream's builds report their usage and errors to Sentry unless told not
-- to. Here the launcher (files/sentry.sh) turns that off, and the check for
-- new versions. SENTRY_CLI_NO_TELEMETRY=0 turns the reports on; the saved
-- setting (`sentry cli defaults telemetry on`) does not, as the variable
-- comes before it. In 4.9.0's source one function decides for usage, traces
-- and error reports (computeTelemetryEffective); the version check has only
-- its own variable.
local sha512 =
	"b890eb074e746d18e9302f6b7452ffcee1353a0f05dfd3648ba12adeac5bfb9c08700ebe13a8f3428e63365e3001ad687bc9a063e78b59919c1e70fc51c693d5"

metadata({
	name = "sentry",
	repo = "extra",
	version = version,
	revision = "1",
	description = "Command-line interface for Sentry (telemetry is off by default; SENTRY_CLI_NO_TELEMETRY=0 turns it on)",
	website = "https://docs.sentry.io/cli/",
	git = "https://github.com/getsentry/toolkit",
	license = "FSL-1.1-ALv2",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Functional Software, Inc. (Sentry)",
		website = "https://sentry.io",
	},
	bins = { "sentry" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	zoios = true,
	tags = { "sentry", "cli", "javascript", "monitoring", "errors" },
	sources = {
		{
			url = {
				"https://github.com/getsentry/toolkit/releases/download/cli%40"
					.. version
					.. "/sentry-"
					.. version
					.. ".tgz",
				"https://registry.npmjs.org/sentry/-/sentry-" .. version .. ".tgz",
			},
			name = "sentry-" .. version .. ".tgz",
			sha512 = sha512,
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/nodejs",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/nodejs",
		},
		optional = {
			"zoi:@core/git: finds the commits of a release",
			"zoi:@main/xdg-utils: opens the browser to log in and to show issues",
		},
	},
	test = {
		required = {
			"zoi:@core/nodejs",
		},
	},
})

function prepare()
	sh.run([[tar -xf "sentry-$VER.tgz"]], { VER = version })
end

function package()
	sh.run([[
		mkdir -p "$ROOT/usr/lib/sentry"
		cp -r package/dist package/package.json "$ROOT/usr/lib/sentry/"
		# Only for programs that use it as a TypeScript library.
		rm "$ROOT"/usr/lib/sentry/dist/index.d.*
		find "$ROOT/usr/lib/sentry" -type f -exec chmod 644 {} +
		install -Dm755 "$PKGLUADIR/files/sentry.sh" "$ROOT/usr/bin/sentry"

		export HOME="$PWD/home" SENTRY_CLI_NO_TELEMETRY=1 DO_NOT_TRACK=1 SENTRY_CLI_NO_UPDATE_CHECK=1
		mkdir -p "$HOME"
		completion() {
			mkdir -p "$ROOT/$(dirname "$2")"
			node "$ROOT/usr/lib/sentry/dist/bin.cjs" cli completion "$1" > "$ROOT/$2"
		}
		completion bash usr/share/bash-completion/completions/sentry
		completion zsh usr/share/zsh/site-functions/_sentry
		completion fish usr/share/fish/vendor_completions.d/sentry.fish
	]])
	zlicense("package/LICENSE.md")
	zlicense("package/THIRD_PARTY_LICENSES.md")
	zdoc("package/README.md")
end

function test()
	-- Its version, its help, and a command that needs an account, refused
	-- without one; no request leaves for Sentry.
	sh.run(
		[[
		export HOME="$(mktemp -d "$PWD/sentry-test.XXXXXX")" NO_COLOR=1
		export SENTRY_CLI_NO_TELEMETRY=1 DO_NOT_TRACK=1 SENTRY_CLI_NO_UPDATE_CHECK=1
		unset SENTRY_AUTH_TOKEN SENTRY_TOKEN
		sentry() { node "$ROOT/usr/lib/sentry/dist/bin.cjs" "$@"; }
		sentry --version | grep -qF "$VER"
		sentry issue list --help | grep -qi 'issue'
		if sentry auth status > "$HOME/log" 2>&1; then
			echo "logged in without an account" >&2
			exit 1
		fi
		cat "$HOME/log"
		grep -q '^exec /usr/bin/node /usr/lib/sentry/dist/bin.cjs' "$ROOT/usr/bin/sentry"

		# The launcher turns telemetry off, unless the user turned it on.
		sed 's|^exec .*|echo "$SENTRY_CLI_NO_TELEMETRY $SENTRY_CLI_NO_UPDATE_CHECK"|' \
			"$ROOT/usr/bin/sentry" > "$HOME/launcher"
		test "$(env -u SENTRY_CLI_NO_TELEMETRY sh "$HOME/launcher")" = "1 1"
		test "$(SENTRY_CLI_NO_TELEMETRY= sh "$HOME/launcher")" = "1 1"
		test "$(SENTRY_CLI_NO_TELEMETRY=0 sh "$HOME/launcher")" = "0 1"
		# And the program still goes by that variable: feedback is refused.
		if env -u DO_NOT_TRACK node "$ROOT/usr/lib/sentry/dist/bin.cjs" cli feedback test > "$HOME/log" 2>&1; then
			echo "telemetry is not off" >&2
			exit 1
		fi
		grep -q 'telemetry is disabled' "$HOME/log"
		grep -rqF SENTRY_CLI_NO_UPDATE_CHECK "$ROOT/usr/lib/sentry/dist"

		grep -q 'complete -F' "$ROOT/usr/share/bash-completion/completions/sentry"
		grep -q '#compdef sentry' "$ROOT/usr/share/zsh/site-functions/_sentry"
		grep -q 'complete .*sentry' "$ROOT/usr/share/fish/vendor_completions.d/sentry.fish"
		rm -rf "$HOME"
	]],
		{ VER = version }
	)
	return true
end
