local version = ZOI.VERSION or "0.0.7"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"e0464b3a7eea9613c4dfbad3111f7d5c618f06895adbf8a927d4025b2177de5b6b77427fe6f6d53f67e1a31553ebd14e4caa5260e74b8b665511ad0f91821f26"

-- The base of the Document Liberation Project's import filters (libwpd,
-- libcdr, libvisio, ...): the document interfaces they write to, the
-- stream classes they read from, and the generators (HTML, SVG, text)
-- their conversion tools use. Built as Arch Linux builds it: the build
-- system regenerated, warnings not fatal, upstream's CppUnit tests.
--
-- main: the library
-- dev:  the headers, .so links and pkg-config files
-- docs: the Doxygen API reference

metadata({
	name = "librevenge",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Base library for writing document import filters (Document Liberation Project)",
	website = "https://sourceforge.net/p/libwpd/wiki/librevenge/",
	git = "https://git.code.sf.net/p/libwpd/librevenge",
	license = "(LGPL-2.1-or-later OR MPL-2.0) AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Document Liberation Project",
		website = "https://wiki.documentfoundation.org/DLP",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "librevenge-0.0.so", "librevenge-generators-0.0.so", "librevenge-stream-0.0.so" },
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
			libs = { "librevenge-0.0.so.0" },
			hints = { dnf = "librevenge", pacman = "librevenge", apt = "librevenge-0.0-0" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"office",
	},
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/libwpd/librevenge/librevenge-" .. version .. "/librevenge-" .. version .. ".tar.xz",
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
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
					"zoi:@main/cppunit:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/librevenge",
				},
			},
			docs = {},
		},
	},
})

local src = "librevenge-" .. version
local dev_files = { "usr/include", "usr/lib/librevenge-0.0.so", "usr/lib/librevenge-generators-0.0.so", "usr/lib/librevenge-stream-0.0.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/librevenge/html" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -vfi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-werror" })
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
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING.LGPL")
	zlicense(src .. "/COPYING.MPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make check, as Arch Linux's check()), then the
		-- staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/librevenge-0.0.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/librevenge-0.0/librevenge/librevenge.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion librevenge-0.0)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion librevenge-generators-0.0)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion librevenge-stream-0.0)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/librevenge/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
