local version = ZOI.VERSION or "2.0.16"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums (and Gentoo's Manifest). Arch also checks
-- the release's signature, made with Dave Beckett's DSA key, whose
-- self-signatures use SHA-1, which Zoi's verifier refuses: the tarball is
-- pinned by hash only.
local sha512 =
	"9bd5cff36390e1e0ef15ac56e5413ecfceb4018cb531a4da8850d3623615f12a93690a78be61f9d9ae7a24e16f6446e356bc2b7f34051ddc077761d85a9b7c44"

-- Raptor 2, as Arch Linux builds it: Arch's patch for libxml2 2.11+
-- (patches/), the build system regenerated, libxml2 and libxslt parsers,
-- curl for fetching URIs, ICU for Unicode normalisation, the rapper tool,
-- upstream's tests. Needed by liblrdf (LADSPA RDF metadata). main has
-- libraptor2, rapper and the manual pages; dev the headers, .so link,
-- pkg-config file and gtk-doc reference.

metadata({
	name = "raptor",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Raptor RDF syntax library: parsers and serializers for RDF/XML, Turtle, N-Triples and more",
	website = "https://librdf.org/raptor/",
	git = "https://github.com/dajobe/raptor",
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
	-- main: libraptor2.so.0 and rapper
	-- dev: the headers, libraptor2.so, pkg-config file and API reference
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "rapper" },
		dev = {},
	},
	sub_provides = {
		main = { "libraptor2.so" },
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
			libs = { "libraptor2.so.0" },
			commands = { "rapper" },
			hints = { dnf = "raptor2", pacman = "raptor", apt = "libraptor2-0" },
		},
	},
	tags = {
		"c",
		"cli",
		"library",
		"rdf",
	},
	sources = {
		{
			url = "https://librdf.org/dist/source/raptor2-" .. version .. ".tar.gz",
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
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gtk-doc",
					"zoi:@core/icu",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/glibc",
					"zoi:@core/icu",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
				},
			},
			dev = {
				required = {
					"zoi:@main/raptor",
				},
			},
		},
	},
})

local src = "raptor2-" .. version
local dev_files = { "usr/include", "usr/lib/libraptor2.so", "usr/lib/pkgconfig", "usr/share/gtk-doc" }

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/raptor-2.0.15-libxml2-2.11.patch"
			autoreconf -fiv
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- ICU is found through pkg-config (ICU no longer ships icu-config).
		autotools.configure(src, { "--disable-static" })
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
		sh.run([[install -Dm644 "$SRC/AUTHORS" "$SRC"/ChangeLog* "$SRC/README" -t "$ROOT/usr/share/doc/raptor/"]], { SRC = src })
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
	zlicense(src .. "/LICENSE-2.0.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (serial, as Arch Linux runs them), then rapper
		-- converting Turtle to N-Triples.
		main = [[
			make -C "$SRC" -j1 check
			test -e "$ROOT/usr/lib/libraptor2.so.0"
			printf '@prefix e: <http://example.org/> .\ne:a e:b "c" .\n' > t.ttl
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/rapper" -q -i turtle -o ntriples t.ttl | grep -q '<http://example.org/b>'
			rm t.ttl
		]],
		dev = [[
			test -f "$ROOT/usr/include/raptor2/raptor2.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion raptor2)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
