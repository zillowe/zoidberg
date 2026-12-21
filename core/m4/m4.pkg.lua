local version = ZOI.VERSION or "1.4.21"
local sha512 = "efe5ec212f6431129a79667f098b2efe2e824122112f73a675deccb9c0d8c9b0bc9e3bf50c9cd5c0b894dc0af1b3f02253e5e67893fb9548a6a9d3bed7c829f7"
-- Release signing key (Eric Blake), listed in the GNU keyring.
local signing_key = "71C2CC22B1C4602927D2F3AAA7A16B4A2527436A"

metadata({
	name = "m4",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "The GNU macro processor",
	website = "https://www.gnu.org/software/m4",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "m4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "m4" },
		hints = { dnf = "m4", pacman = "m4" },
	},
	tags = { "c", "build-tool", "macro-processor" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/m4/m4-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/m4/m4-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/m4/m4-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- Arch packaging assumes the base-devel group
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/tar",
					"zoi:@core/xz",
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

function build()
	cmd(
		[[
		cd "m4-$VER"
		./configure \
			--prefix=/usr \
			--disable-gcc-warnings
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[make -C "m4-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("m4-" .. version .. "/COPYING")
end

function test()
	-- m4's own test suite (checks/; not tests/, gnulib's tests of its
	-- portability layer, one of which hangs on CI runners); then the
	-- staged m4 expands a macro with arithmetic.
	cmd(
		[[
		make -C "m4-$VER/checks" check
		"$ROOT/usr/bin/m4" --version | grep -qF "$VER"
		printf 'define(`zoi'"'"', `$1-eval($2 * 7)'"'"')zoi(`x'"'"', 6)\n' | "$ROOT/usr/bin/m4" | grep -qx 'x-42'
	]],
		opts
	)
	return true
end
