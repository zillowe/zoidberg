local version = ZOI.VERSION or "1.20"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"10a1836e4dc50b2b75da8892ce0a21451d2c001e46344c69d29c7d0c26d4910ba035c115aca55b9913761f7ff6d861db0619a0ff9c23be833d84c101867efadd"
-- Release signing key (Kamila Szewczyk), listed in Arch Linux's validpgpkeys.
local signing_key = "6C222EA6B2BD216AA406516AC868F0B6DE38409D"

-- As Arch Linux builds it: its patch making the tarballs automake-generated
-- `make dist` produces reproducible (patches/), and its test suite. Rocky
-- Linux's patches (for 1.16.5) are upstream by 1.20.

metadata({
	name = "automake",
	repo = "core",
	version = version,
	revision = "2",
	description = "A GNU tool for automatically creating Makefiles",
	website = "https://www.gnu.org/software/automake",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = {
		"aclocal",
		"aclocal-" .. version,
		"automake",
		"automake-" .. version,
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "automake" },
		hints = { dnf = "automake", pacman = "automake" },
	},
	tags = { "perl", "build-tool", "autoconf" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/automake/automake-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/automake/automake-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/automake/automake-" .. version .. ".tar.xz",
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
					"zoi:@core/autoconf",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/texinfo",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/perl",
		},
	},
})

local src = "automake-" .. version

function prepare()
	once.run("prepared", function()
		-- The patch only changes the installed tar.m4 macro: its old
		-- timestamp is kept, so make does not regenerate automake's own
		-- aclocal.m4 and configure from it.
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/enable-reproducible-builds.patch"
			touch -r aclocal.m4 m4/tar.m4
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {})
		autotools.make(src, { "GZIP_ENV=-9 -n" })
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite (as Arch Linux runs it), then the installed
	-- automake and aclocal run (their Perl modules and data are found
	-- under the staged tree through their environment variables).
	autotools.check(src)
	sh.run(
		[[
		v="$(echo "$VER" | cut -d. -f1,2)"
		export AUTOMAKE_PERLLIBDIR="$ROOT/usr/share/automake-$v" AUTOMAKE_LIBDIR="$ROOT/usr/share/automake-$v" \
			ACLOCAL_AUTOMAKE_DIR="$ROOT/usr/share/aclocal-$v"
		"$ROOT/usr/bin/automake" --version | grep -F "$VER"
		"$ROOT/usr/bin/aclocal" --version | grep -F "$VER"
	]],
		{ VER = version }
	)
	return true
end
