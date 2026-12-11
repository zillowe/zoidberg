local version = ZOI.VERSION or "2.3.3"
local sha512 = "f882f09e3fcd53427de0f233c9fc3ab15497f2323007be9a084696c8cf810ffe2726cd003149e757df26198b390b9f8c1ff411dc6473513457bd0f94722f8490"
-- Release signing key (John E. Davis), as listed by Arch Linux. The hash
-- matches Gentoo's Manifest (sha512).
local signing_key = "64083373E9E1DE997EBBE7784B82D0B82930237D"

metadata({
	name = "slang",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "S-Lang is a powerful interpreted language",
	website = "https://www.jedsoft.org/slang/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "John E. Davis",
		website = "https://www.jedsoft.org/slang/",
	},
	bins = { "slsh" },
	provides = { "libslang.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libslang.so.2" },
		hints = { dnf = "slang", pacman = "slang" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	backup = {
		"${usrroot}/etc/slsh.rc",
	},
	tags = { "c", "library", "interpreter", "terminal" },
	sources = {
		{
			url = "https://www.jedsoft.org/releases/slang/slang-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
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
					"zoi:@core/ncurses",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- The zlib module
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Options follow Arch Linux's PKGBUILD, except that the pcre module is
	-- not built: it needs the legacy PCRE (pcre1) library, which Zoidberg
	-- does not have (only PCRE2, whose API the module does not support).
	-- The onig and png modules are disabled explicitly, as in Arch's build,
	-- where those libraries are absent.
	cmd(
		[[
		cd "slang-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--without-pcre \
			--without-onig \
			--without-png
		make
		make check
	]],
		opts
	)
end

function package()
	cmd([[make -C "slang-$VER" DESTDIR="$ROOT" install-all]], opts)

	zlicense("slang-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libslang.so"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/slsh" --version | grep -q "S-Lang version: $VER"
	]],
		opts
	)
	return true
end
