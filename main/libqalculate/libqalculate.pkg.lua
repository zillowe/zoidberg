local version = ZOI.VERSION or "5.13.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with its configure
-- script); the hash is the sha256 digest GitHub publishes for the asset.
-- Upstream signs nothing (Arch Linux builds the git tag and runs
-- autogen.sh).
local sha256 = "81af6c54018d5cbc9ce4df5a82c3ffb7b195193d72dcabb904f522b69936f3e6"

-- The Qalculate! calculation library and its command-line calculator
-- (qalc), as Arch Linux builds libqalculate: arbitrary precision with GMP
-- and MPFR, Unicode-aware names with ICU, exchange rate downloads with
-- libcurl, readline in qalc, and the API reference (Doxygen). Plotting runs
-- gnuplot (main/gnuplot, an optional dependency as in Arch Linux) when it
-- is installed.
--   main: libqalculate, qalc, its man page and the definitions
--   dev:  headers, the .so link and the pkg-config file
--   docs: the API reference

metadata({
	name = "libqalculate",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Multi-purpose desktop calculator",
	website = "https://qalculate.github.io/",
	git = "https://github.com/Qalculate/libqalculate",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hanna Knutsson and the Qalculate! contributors",
		website = "https://qalculate.github.io/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "qalc" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libqalculate.so" },
		dev = {},
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libqalculate.so.23" },
			hints = { dnf = "libqalculate", pacman = "libqalculate", apt = "libqalculate23" },
		},
	},
	tags = { "c++", "library", "calculator", "math", "cli" },
	sources = {
		{
			url = "https://github.com/Qalculate/libqalculate/releases/download/v"
				.. version
				.. "/libqalculate-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gmp",
					"zoi:@core/icu",
					"zoi:@core/intltool",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/mpfr",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/icu",
					"zoi:@core/libxml2",
					"zoi:@core/mpfr",
					"zoi:@core/readline",
				},
				optional = {
					"zoi:@main/gnuplot:plotting (qalc's plot() and Qalculate!'s plot dialog)",
				},
			},
			dev = {
				required = {
					"zoi:@core/gmp",
					"zoi:@core/libxml2",
					"zoi:@core/mpfr",
					"zoi:@main/libqalculate",
				},
			},
			docs = {},
		},
	},
})

local src = "libqalculate-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libqalculate.so",
	"usr/lib/pkgconfig",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/libqalculate.la" })
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests (make check), then the staged qalc: exact
		-- arithmetic beyond 64 bits.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libqalculate.so.23"
			"$ROOT/usr/bin/qalc" -t -s 'exp off' '2^100' | grep -q '^1267650600228229401496703205376$'
			test -f "$ROOT/usr/share/qalculate/units.xml"
			test -f "$ROOT/usr/share/man/man1/qalc.1"
			# Plotting runs the gnuplot command.
			grep -aq 'gnuplot' "$ROOT/usr/lib/libqalculate.so.23"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libqalculate/qalculate.h"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists libqalculate
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libqalculate/reference/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
