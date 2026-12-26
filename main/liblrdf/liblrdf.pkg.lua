local version = ZOI.VERSION or "0.6.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; matches Arch Linux's sha512sums (and
-- Gentoo's Manifest). Upstream publishes no signature.
local sha512 =
	"7732813eec704aef984d056de254e4fa049fdd0a7444b6a88f75f012afe9c587cbd1295f027c77361fa42bc097cdce9d9cabdba6b86e99a3c14805d84258df1c"

-- As Arch Linux builds it: the build system regenerated, Raptor 2 for RDF
-- parsing (its include path added to the flags, as Arch does), the LADSPA
-- RDF schema files, upstream's tests. main has liblrdf and the schema data;
-- dev the header, .so link and pkg-config file.

metadata({
	name = "liblrdf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for manipulating RDF metadata of LADSPA plugins",
	website = "https://github.com/swh/LRDF",
	git = "https://github.com/swh/LRDF",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steve Harris",
		website = "https://github.com/swh/LRDF",
	},
	-- main: liblrdf.so.2 and the LADSPA RDF schema
	-- dev: the header, liblrdf.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "liblrdf.so" },
		dev = {},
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
			libs = { "liblrdf.so.2" },
			hints = { dnf = "liblrdf", pacman = "liblrdf", apt = "liblrdf0" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"ladspa",
		"rdf",
	},
	sources = {
		{
			url = "https://github.com/swh/LRDF/archive/v" .. version .. ".tar.gz",
			name = "liblrdf-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/ladspa:dev",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/raptor:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/raptor",
				},
			},
			dev = {
				required = {
					"zoi:@main/liblrdf",
					"zoi:@main/raptor:dev",
				},
			},
		},
	},
})

local src = "LRDF-" .. version
local dev_files = { "usr/include", "usr/lib/liblrdf.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -vfi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[
			cd "$SRC"
			export CFLAGS="$(pkg-config --cflags raptor2) ${CFLAGS:-}"
			export CXXFLAGS="$(pkg-config --cflags raptor2) ${CXXFLAGS:-}"
			./configure --prefix=/usr --disable-static
		]], { SRC = src })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
		sh.run([[install -Dm644 "$SRC/AUTHORS" "$SRC/ChangeLog" "$SRC/NEWS" "$SRC/README" -t "$ROOT/usr/share/doc/liblrdf/"]], { SRC = src })
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (reading the bundled LADSPA RDF examples),
		-- without remove_test, which wants swh-plugins' data in
		-- /usr/local.
		main = [[
			make -C "$SRC" check TESTS="showtaxonomy dumpstatements export_test subclass_test add_test instances_test multi_test setting_test scale_test"
			test -e "$ROOT/usr/lib/liblrdf.so.2"
			test -f "$ROOT/usr/share/ladspa/rdf/ladspa.rdfs"
		]],
		dev = [[
			test -f "$ROOT/usr/include/lrdf.h"
			# The release still calls itself 0.5.0 in configure.ac.
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" lrdf
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
