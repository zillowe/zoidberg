local version = ZOI.VERSION or "2.1.358"
local sh = REQUIRE("sh")
-- Non-free (Zoidberg guidelines, 3.5) and a repackaged upstream binary
-- (3.4): Claude Code, Anthropic's coding agent for the terminal. Anthropic
-- publishes it only as binaries (a Bun program compiled into one
-- executable) under "all rights reserved"; its use is subject to
-- Anthropic's terms (code.claude.com/docs/en/legal-and-compliance). It is
-- packaged because people work with it; there is no source to build.
--
-- Local only (zpa = false, zsa = false): the licence grants no right to
-- redistribute the binary, and Arch Linux keeps it in the AUR. CI does not
-- build or publish it; the installing machine downloads it from Anthropic
-- and stages it as published (Anthropic's terms forbid modifying it).
--
-- The native build from Anthropic's release server, as the AUR's
-- claude-code package installs it. Each release publishes manifest.json
-- with the sha256 of every platform's binary, signed (manifest.json.sig) by
-- Anthropic's release key, 31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE
-- ("Anthropic Claude Code Release Signing <security@anthropic.com>"),
-- published at https://downloads.claude.ai/keys/claude-code.asc with its
-- fingerprint in Anthropic's setup documentation. The binaries' hashes
-- below are the manifest's (equal to the AUR's sha256sums); the manifest
-- itself is pinned and its signature checked, and prepare() checks the
-- binary against it as well. Only amd64 is enabled for now.
local sha256 = {
	["linux-x64"] = "b4867406bbf4053e627d466a46dde08b509962e4f0cd240deefc08ed440617d5",
	["linux-arm64"] = "8e28298e689f84b8fbe66f09ecf9acade601a50383a2bf4631bb33dd1c21c401",
}
local manifest_sha512 = "9f182ad754eda20c27006a13df3fe1ba15affa4a54abde014860e68d371dd93d5f5f66a9397657d1c537372339ef62b90a7a4572dca347439884cfe3483cbea5"
local signing_key = "31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE"
-- Anthropic's platform names.
local platform = ({ amd64 = "linux-x64", arm64 = "linux-arm64" })[SYSTEM.ARCH] or "linux-x64"
local release = "https://downloads.claude.ai/claude-code-releases/" .. version
--
-- Installed as the AUR installs it: the binary in /opt/claude-code/bin and
-- a /usr/bin/claude launcher that turns off Claude Code's own updater (Zoi
-- updates it) and its check for the native installer's layout.

metadata({
	name = "claude-code",
	repo = "extra",
	version = version,
	revision = "1",
	-- A compiled Bun program keeps its code after the ELF, which stripping
	-- would destroy; and Anthropic's binary is staged as published.
	debug = { strip = false },
	description = "Anthropic's agentic coding tool that lives in your terminal",
	website = "https://code.claude.com",
	git = "https://github.com/anthropics/claude-code",
	license = "LicenseRef-Anthropic-Claude-Code",
	-- Not redistributable: no prebuilt archive, no source bundle.
	zpa = false,
	zsa = false,
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anthropic PBC",
		website = "https://www.anthropic.com",
	},
	bins = { "claude" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	-- Not ZoiOS-only: Anthropic's portable binary, which runs on other
	-- systems too.
	tags = { "ai", "agent", "cli", "tui", "coding", "proprietary" },
	sources = {
		{
			url = release .. "/" .. platform .. "/claude",
			name = "claude",
			sha256 = sha256[platform],
			extract = false,
		},
		{
			url = release .. "/manifest.json",
			name = "manifest.json",
			sha512 = manifest_sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@main/jq",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		-- As the AUR's claude-code.
		optional = {
			"zoi:@core/bubblewrap: sandboxing of the commands Claude runs",
			"zoi:@core/git: let Claude use git",
			"zoi:@main/glab: let Claude use GitLab",
			"zoi:@main/ripgrep: file search with the system's rg (USE_BUILTIN_RIPGREP=0)",
			"zoi:@main/socat: sandboxing of the commands Claude runs",
			"zoi:@main/tmux: split panes for agent teams",
		},
	},
	test = {
		required = {
			"zoi:@core/grep",
		},
	},
})

-- Every shell step gets the version and Anthropic's platform name.
local env = { VER = version, PLATFORM = platform }

function prepare()
	-- The binary is the one the signed manifest lists for this platform.
	sh.run(
		[[
		jq -e --arg v "$VER" '.version == $v' manifest.json > /dev/null
		sum="$(jq -er --arg p "$PLATFORM" '.platforms[$p].checksum' manifest.json)"
		echo "$sum  claude" | sha256sum -c -
	]],
		env
	)
end

function package()
	sh.run(
		[[
		install -Dm755 claude "$ROOT/opt/claude-code/bin/claude"
		install -Dm755 "$PKGLUADIR/files/claude.sh" "$ROOT/usr/bin/claude"
	]],
		env
	)
	zlicense("${pkgluadir}/files/LICENSE.LicenseRef-Anthropic-Claude-Code", "LICENSE")
end

function test()
	sh.run(
		[[
		test -x "$ROOT/opt/claude-code/bin/claude"
		test -x "$ROOT/usr/bin/claude"
		cmp claude "$ROOT/opt/claude-code/bin/claude"
		HOME="$(mktemp -d)" "$ROOT/opt/claude-code/bin/claude" --version | grep -q "$VER"
	]],
		env
	)
	return true
end
