local version = ZOI.VERSION or "2.73"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"be051d542f9bd93752eccbdc9b1f3cf1fa4069a153ef34edd5303bfdf162e24d56e33e70df1b978cebb8d1139a82417bb8299cfe6c38cff8613040a829cc624f"
-- Release signing key (Zack Weinberg), listed in Arch Linux's validpgpkeys.
local signing_key = "82F854F3CE73174B8B63174091FCC32B6769AA64"

-- As Arch Linux builds it, with its test suite (Rocky Linux is on 2.71,
-- whose two patches are upstream since 2.72; its config.site and Emacs mode
-- belong to its autoconf-latest scheme). Without the GNU coding standards
-- manual, which other packages ship.

metadata({
	name = "autoconf",
	repo = "core",
	version = version,
	revision = "5",
	description = "A GNU tool for automatically configuring source code",
	website = "https://www.gnu.org/software/autoconf",
	git = "https://git.savannah.gnu.org/git/autoconf.git",
	license = "GPL-2.0-or-later AND GPL-3.0-or-later WITH Autoconf-exception-3.0",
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
		"autoconf",
		"autoheader",
		"autom4te",
		"autoreconf",
		"autoscan",
		"autoupdate",
		"ifnames",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "autoconf" },
		hints = { dnf = "autoconf", pacman = "autoconf", apt = "autoconf" },
	},
	tags = { "perl", "build-tool", "autoconf", "m4" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/autoconf/autoconf-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/autoconf/autoconf-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/autoconf/autoconf-" .. version .. ".tar.xz",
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
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/perl",
					-- the test suite (C, C++ and Fortran checks)
					"zoi:@core/gcc",
					"zoi:@core/gcc:gcc-fortran",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/diffutils",
			"zoi:@core/gawk",
			"zoi:@core/m4",
			"zoi:@core/perl",
		},
	},
})

local src = "autoconf-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	files.remove({ "usr/share/info/standards.info" })

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYINGv3")
	zlicense(src .. "/COPYING.EXCEPTION")
end

function test()
	-- Upstream's test suite, without the two tests Arch Linux leaves out
	-- (227 and 294, which depend on the build host), then the installed
	-- autoconf generates a working configure script (its configuration
	-- names /usr/share/autoconf, so a copy points it at the staged tree).
	sh.run(
		[[
		make -C "$SRC" -j"$(nproc)" check TESTSUITEFLAGS="-j$(nproc) 1-226 228-293 295-"
		dir="$(mktemp -d)"
		data="$ROOT/usr/share/autoconf"
		sed "s|/usr/share/autoconf|$data|g" "$data/autom4te.cfg" > "$dir/autom4te.cfg"
		printf 'AC_INIT([hello], [1.0])\nAC_PROG_CC\nAC_OUTPUT\n' > "$dir/configure.ac"
		(
			cd "$dir"
			export AUTOM4TE="$ROOT/usr/bin/autom4te" AUTOM4TE_CFG="$dir/autom4te.cfg" \
				autom4te_perllibdir="$data" AC_MACRODIR="$data" trailer_m4="$data/autoconf/trailer.m4"
			"$ROOT/usr/bin/autoconf"
			sh ./configure --help | grep -q 'hello 1.0'
		)
		rm -rf "$dir"
	]],
		{ SRC = src }
	)
	return true
end
