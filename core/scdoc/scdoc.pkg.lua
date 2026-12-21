local version = ZOI.VERSION or "1.11.5"
-- scdoc releases are not signed. The hash matches Arch Linux's PKGBUILD,
-- Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 = "643209f9b5783d1792eeec2d1cf9ec0838d51adb1b507110aa10bf8963f1df816f6832cb0912a9e9ac698292f1a211dc99368e754636104f0f43f37fa61c179f"

metadata({
	name = "scdoc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tool for generating roff manual pages",
	website = "https://git.sr.ht/~sircmpwn/scdoc",
	git = "https://git.sr.ht/~sircmpwn/scdoc",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Drew DeVault",
		website = "https://git.sr.ht/~sircmpwn/scdoc",
	},
	bins = { "scdoc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "scdoc" },
		hints = { dnf = "scdoc", pacman = "scdoc" },
	},
	tags = { "c", "cli", "documentation", "man" },
	sources = {
		{
			-- Fallbacks: Gentoo's and Alpine's distfile mirrors hold the same
			-- archive, renamed. The Gentoo directory is BLAKE2b(file name)[:2];
			-- update it on bumps.
			url = {
				"https://git.sr.ht/~sircmpwn/scdoc/archive/" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/07/scdoc-" .. version .. ".tar.gz",
				"https://distfiles.alpinelinux.org/distfiles/edge/scdoc-" .. version .. ".tar.gz",
			},
			name = "scdoc-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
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
		cd "scdoc-$VER"
		make PREFIX=/usr
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "scdoc-$VER"
		make PREFIX=/usr DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("scdoc-" .. version .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux's check() runs them; then the staged
	-- scdoc turns a page into roff.
	cmd(
		[[
		make -C "scdoc-$VER" check
		printf 'test(1)\n\n# NAME\n\ntest - a test\n' | "$ROOT/usr/bin/scdoc" | grep -q '^\.TH'
	]],
		opts
	)
	return true
end
