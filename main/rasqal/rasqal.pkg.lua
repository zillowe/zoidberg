local version = ZOI.VERSION or "0.9.33"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums. Arch also checks the release's
-- signature, made with Dave Beckett's DSA key, whose self-signatures use
-- SHA-1, which Zoi's verifier refuses (as for @main/raptor): the tarball
-- is pinned by hash only.
local sha512 =
	"05728682797470db9e51d156012e8fde9dec1554d107372faa11cbe6cdc3356e92386f4f8de6d7c41e3100b76f9b1c6809102a913829cddbd2ff29043c04d522"

-- Rasqal, the RDF query library (SPARQL 1.0/1.1 parsing and execution)
-- under Redland, which LibreOffice uses for document metadata. Built as
-- Arch Linux builds it: Arch's patch for PCRE2 (patches/), the build
-- system regenerated, a release build, MPFR for decimals, libuuid for
-- UUIDs, the roqet query tool, upstream's tests (make -k check, as Arch).
--
-- main: librasqal, roqet and the manual pages
-- dev:  the headers, .so link, pkg-config file, rasqal-config and the
--       gtk-doc reference

metadata({
	name = "rasqal",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "RDF query library: SPARQL parsing, construction and execution",
	website = "https://librdf.org/rasqal/",
	git = "https://github.com/dajobe/rasqal",
	license = "Apache-2.0 OR GPL-2.0-or-later OR LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dave Beckett",
		website = "https://www.dajobe.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "roqet" },
		dev = { "rasqal-config" },
	},
	sub_provides = {
		main = { "librasqal.so" },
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
			libs = { "librasqal.so.3" },
			commands = { "roqet" },
			hints = { dnf = "rasqal", pacman = "rasqal", apt = "librasqal3t64" },
		},
	},
	tags = { "c", "cli", "library", "rdf", "sparql" },
	sources = {
		{
			url = "https://download.librdf.org/source/rasqal-" .. version .. ".tar.gz",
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
					"zoi:@core/gtk-doc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/mpfr",
					"zoi:@core/patch",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/util-linux",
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
					"zoi:@core/mpfr",
					"zoi:@core/pcre2",
					"zoi:@core/util-linux",
					"zoi:@main/raptor",
				},
			},
			dev = {
				required = {
					"zoi:@main/raptor:dev",
					"zoi:@main/rasqal",
				},
			},
		},
	},
})

local src = "rasqal-" .. version
local dev_files = {
	"usr/bin/rasqal-config",
	"usr/include",
	"usr/lib/librasqal.so",
	"usr/lib/pkgconfig",
	"usr/share/gtk-doc",
	"usr/share/man/man1/rasqal-config.1*",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/0001-Add-support-for-PCRE-V2-and-prefer-it.patch"
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--enable-release" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	if sub == "main" then
		files.remove(dev_files)
		sh.run([[install -Dm644 "$SRC"/ChangeLog* "$SRC/README" "$SRC/NEWS" -t "$ROOT/usr/share/doc/rasqal/"]], { SRC = src })
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/LICENSE-2.0.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make -k check, as Arch Linux's check()), then
		-- roqet running a SPARQL query over a Turtle file.
		main = [[
			make -C "$SRC" -k check
			printf '@prefix e: <http://example.org/> .\ne:a e:name "office" .\n' > rasqal-test.ttl
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/roqet" -q -D rasqal-test.ttl \
				-e 'SELECT ?n WHERE { ?s <http://example.org/name> ?n }' | grep -q 'office'
			rm rasqal-test.ttl
		]],
		dev = [[
			test -f "$ROOT/usr/include/rasqal/rasqal.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion rasqal)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
