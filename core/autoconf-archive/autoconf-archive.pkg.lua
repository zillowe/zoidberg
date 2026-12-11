local version = ZOI.VERSION or "2026.11.11"
-- The hash matches Alpine Linux's APKBUILD.
local sha512 = "1d2f340c3485594da9b1feb25862a8e738eaacc6698c52514c92bd4c968554eaa6d79591dd776c4794c3580f1b3c8ef6d190b246dbd0875b96be15a564c9958f"
-- 1A4F63A13A4649B632F65EE141BC28FE99089D72: Peter Simons, the Autoconf Archive's maintainer; listed as a valid key by Arch Linux.
local signing_keys = { "1A4F63A13A4649B632F65EE141BC28FE99089D72" }

metadata({
	name = "autoconf-archive",
	repo = "core",
	version = version,
	revision = "1",
	description = "A collection of freely re-usable Autoconf macros",
	website = "https://www.gnu.org/software/autoconf-archive/",
	license = "GPL-3.0-or-later WITH Autoconf-exception-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Autoconf Archive authors",
		website = "https://www.gnu.org/software/autoconf-archive/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "build-tool", "autoconf" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/autoconf-archive/autoconf-archive-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/autoconf-archive/autoconf-archive-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/autoconf",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "autoconf-archive-$VER"
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "autoconf-archive-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("autoconf-archive-" .. version .. "/COPYING")
	zlicense("autoconf-archive-" .. version .. "/COPYING.EXCEPTION")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/share/aclocal/ax_cxx_compile_stdcxx.m4"
	]],
		opts
	)
	return true
end
