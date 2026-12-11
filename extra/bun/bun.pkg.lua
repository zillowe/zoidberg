local version = ZOI.VERSION or "1.4.5"
-- Repackaged upstream binary (Zoidberg guidelines, 3.4): building Bun needs
-- a working Bun to start from, plus a pinned fork of WebKit, LLVM, Rust and
-- Ruby (Arch Linux bootstraps its build from this same release zip). Move it
-- to a source build once Zoidberg can build Bun.
--
-- The x64 "baseline" build, which also runs on CPUs without AVX2. Upstream
-- publishes SHASUMS256.txt clear-signed by its release bot, Robobun
-- <robobun@oven.sh> (signed in .github/workflows/release.yml). Bun does not
-- publish the key itself; it was taken from keys.openpgp.org, which lists
-- the robobun@oven.sh identity only once that address has confirmed it.
local sha512 = "b235cdf43041774eba6df37420b0de87ff6346feda821a9fd695987881bfa479f0198b1ace17f68dbd849bb0bc193e4398211c5f3c0e9475b358397bc29b6659"
local signing_key = "F3DCC08A8572C0749B3E18888EAB4D40A7B22B59"
-- The shell completions from the release's tag, which the zip does not
-- include.
local completions = {
	["bun.bash"] = "79cb243973b3cabcb8cec96c90830046c4f99f1dce80e160ac5cf2974e32c6ed64a6ff3c8070ef74a4f657c9a623da6f8bb6da77e775b30ee98bcf4a42013cef",
	["bun.zsh"] = "27efbc14d12584ffd60b1c458334f91a9fa54bbc8be861931e7f7527f0df43b4a8204455cb55b1cdfe371ed0e24f0e6221bfe77e5e4c78b1f4446aa800b34142",
	["bun.fish"] = "a8c3bf4415530e7197c40a950b052ebff793629a0765ff1572b9040a9b90795d7e9c062ce685f9af3080642092e9cd35914d78f98f24e680487888ca4e9beaf7",
}
-- The release's clear-signed SHASUMS256.txt.asc. Zoi checks only detached
-- signatures, so prepare() checks this one.
local sums_sha512 = "ce440e37f532677a29019b0a0014232b8aef4003b3c26a27552e836bbc2ce82b6f8519108785435166470263e0f8ac69a7827e337f9587c98a1f28b7cbd0ba7e"

local release = "https://github.com/oven-sh/bun/releases/download/bun-v" .. version
local sources = {
	-- Unpacked by prepare() with unzip, which keeps the binary's mode.
	{ url = release .. "/bun-linux-x64-baseline.zip", sha512 = sha512, extract = false },
	{ url = release .. "/SHASUMS256.txt.asc", sha512 = sums_sha512 },
}
local completion_files = {}
for file in pairs(completions) do
	table.insert(completion_files, file)
end
table.sort(completion_files)
for _, file in ipairs(completion_files) do
	table.insert(sources, {
		url = "https://raw.githubusercontent.com/oven-sh/bun/bun-v" .. version .. "/completions/" .. file,
		sha512 = completions[file],
	})
end

metadata({
	name = "bun",
	repo = "extra",
	version = version,
	revision = "2",
	-- Upstream's binary, byte for byte.
	debug = { strip = false },
	description = "Incredibly fast JavaScript runtime, bundler, test runner, and package manager - all in one",
	website = "https://bun.com",
	git = "https://github.com/oven-sh/bun",
	-- Bun is MIT; it statically links JavaScriptCore (LGPL-2.0-or-later) and
	-- the other libraries LICENSE.md lists.
	license = "MIT AND LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Oven and the Bun contributors",
		website = "https://bun.com",
	},
	bins = { "bun", "bunx" },
	scope = "system",
	-- Upstream's portable binary also installs for one user (as Bun's own
	-- installer does) or a project.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	-- Not ZoiOS-only: upstream's portable binary, which runs on other systems too. There,
	-- the host provides its ZoiOS-only dependencies (their compat tables).
	tags = { "javascript", "typescript", "runtime", "bundler", "package-manager" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/gawk",
					"zoi:@core/sed",
					"zoi:@core/unzip",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		# SHASUMS256.txt.asc is clear-signed: split it into the signed text
		# (without the final newline, which is not signed) and a detached
		# signature, which verifySignature() checks.
		awk 'f == 0 && /^$/ { f = 1; next } /^-----BEGIN PGP SIGNATURE-----$/ { exit } f == 1' \
			SHASUMS256.txt.asc | sed 's/^- //' | head -c -1 > SHASUMS256.txt
		sed -n '/^-----BEGIN PGP SIGNATURE-----$/,/^-----END PGP SIGNATURE-----$/p' \
			SHASUMS256.txt.asc > SHASUMS256.txt.sig
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature("SHASUMS256.txt", "SHASUMS256.txt.sig", key) then
		error("bad upstream signature on SHASUMS256.txt")
	end
	cmd(
		[[
		grep "  bun-linux-x64-baseline.zip\$" SHASUMS256.txt | sha256sum -c -
		unzip -q bun-linux-x64-baseline.zip
	]],
		opts
	)
end

-- Where the programs go: /usr/bin in system scope; in user (or project)
-- scope the package's store directory, which Zoi puts shims in front of.
local function bin_dir()
	if ZOI.scope == "system" then
		return LOCATION.ROOT .. "/usr/bin"
	end
	return LOCATION.PKGSTORE .. "/bin"
end

function package()
	-- bunx is bun under another name, as Bun's own installer sets it up.
	cmd(
		[[
		install -Dm755 bun-linux-x64-baseline/bun "$BIN/bun"
		ln -s bun "$BIN/bunx"
		mkdir -p gen
		cp bun.bash gen/bun
		cp bun.zsh gen/_bun
		cp bun.fish gen/bun.fish
	]],
		{ check = true, env = { BIN = bin_dir() } }
	)
	zshell("gen/bun", "bash")
	zshell("gen/_bun", "zsh")
	zshell("gen/bun.fish", "fish")
	-- The zip carries no license; this is upstream's LICENSE.md at the
	-- release's tag.
	zlicense("${pkgluadir}/files/LICENSE.md", "LICENSE.md")
end

function test()
	cmd(
		[[
		"$BIN/bun" --version | grep -qx "$VER"
		"$BIN/bun" -e 'if (1 + 1 !== 2) process.exit(1)'
	]],
		{ check = true, env = { VER = version, BIN = bin_dir() } }
	)
	return true
end
