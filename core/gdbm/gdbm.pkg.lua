local version = ZOI.VERSION or "1.26"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's sha512sums.
local sha512 =
	"44aafe254f0950a8f5215d8f1337674f07b19f2a375f6eb19a7e39690028c80c3774b705c2b76b470ae74042b21f2ca77d02f6f57aa2ee50296db801220a3352"
-- Release signing key (Sergey Poznyakoff), from upstream's published keys.
local signing_key = "4BE4E62655488EB92ABB468F79FFD94BFCE230B1"

-- As Arch Linux builds it, with the ndbm/dbm compatibility library and
-- upstream's test suite. Rocky Linux's patch is for 1.23.

metadata({
	name = "gdbm",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "GNU database library",
	website = "https://www.gnu.org/software/gdbm/",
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
	bins = { "gdbmtool", "gdbm_dump", "gdbm_load" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgdbm.so.6", "libgdbm_compat.so.4" },
		hints = { dnf = "gdbm-libs", pacman = "gdbm" },
	},
	tags = { "c", "library", "database" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/gdbm/gdbm-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/gdbm/gdbm-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/gdbm/gdbm-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/readline",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/readline",
		},
	},
})

local src = "gdbm-" .. version

function build()
	autotools.configure(src, { "--disable-static", "--enable-libgdbm-compat" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		rm -f "$ROOT/usr/share/info/dir"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]])
	zlicense(src .. "/COPYING")
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
	zdoc(src .. "/NOTE-WARNING")
end

function test()
	-- Upstream's test suite, as Arch Linux and Rocky Linux run it; then
	-- the staged gdbmtool stores, fetches and counts records in a database.
	autotools.check(src)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		t="$ROOT/usr/bin/gdbmtool"
		"$t" --version | grep -qF "$VER"
		test -e "$ROOT/usr/lib/libgdbm_compat.so.4"
		rm -f gdbm-test.db
		printf 'store apple red\nstore banana yellow\ncount\n' | "$t" gdbm-test.db | grep -qx 'There are 2 items in the database.'
		test "$("$t" -r gdbm-test.db fetch banana)" = yellow
		rm -f gdbm-test.db
	]],
		{ VER = version }
	)
	return true
end
