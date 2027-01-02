local version = ZOI.VERSION or "1.5.0"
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
local sha512 = "5e52d86896db2eb066e4f638fe5c2be7b74a717e2bedc774bb0910312ae233355909ae28a3cd3a00f37821c590624d725bf961a9d848f31c87a495bc2ad40fc7"
local signing_key = "F3DCC08A8572C0749B3E18888EAB4D40A7B22B59"
-- The shell completions from the release's tag, which the zip does not
-- include.
local completions = {
	["bun.bash"] = "cdeefd558edcf89b4f38603430091f8bb7a36e4f02a8c2b530790c4d2c79ad030bc7b74058a9cd39217d4bb7f98d35e911bf876eec42a77643000d566007d1d3",
	["bun.zsh"] = "139e5c1b43fab5a2faf4e5e5afdcae9432590b3a44be944b146cfa4c6b375a2b3babe2aafe9f0f7d1ddd05aeb7f3ef998de4ce2d2941897bf379e32d8720497e",
	["bun.fish"] = "785bba086e90074998b175ad66aa5ff141771db074cfc0db37ce347d19ea4375f20939af5a0abbc66611aa6d77bd578aaa78cb2af3656ef484b75e323722da0d",
}
-- The release's clear-signed SHASUMS256.txt.asc. Zoi checks only detached
-- signatures, so prepare() checks this one.
local sums_sha512 = "50f063782f5dc8d18b8c9fe2b9e5b2ab82a73062743a313699123dc1847a1dacf3c556cc8e84b6913d1a54c18e32701c2279cdbef901f4e3ecd5f8c987e7c693"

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
	revision = "1",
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
