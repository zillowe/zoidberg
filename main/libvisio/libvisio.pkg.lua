local version = ZOI.VERSION or "0.1.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"d92596ff111cc8139da974c197e81f26199c2d2a61c909bb5a9951d038d2ed91dea7818ec74ac20a8c3727994ade96a6a7a75c4b6d2759a59e690736a793c4df"

-- Microsoft Visio (VSD, VSDX, VSS) import for LibreOffice and Inkscape,
-- as Arch Linux builds it, with the conversion tools and upstream's
-- CppUnit tests.
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libvisio",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for importing Microsoft Visio diagrams",
	website = "https://wiki.documentfoundation.org/DLP/Libraries/libvisio",
	git = "https://git.libreoffice.org/libvisio",
	license = "MPL-2.0",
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
		main = { "vsd2raw", "vsd2text", "vsd2xhtml", "vss2raw", "vss2text", "vss2xhtml" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libvisio-0.1.so" },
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
			libs = { "libvisio-0.1.so.1" },
			hints = { dnf = "libvisio", pacman = "libvisio", apt = "libvisio-0.1-1" },
		},
	},
	tags = {
		"cpp",
		"library",
		"graphics",
		"visio",
	},
	sources = {
		{
			url = "https://dev-www.libreoffice.org/src/libvisio/libvisio-" .. version .. ".tar.xz",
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
					"zoi:@core/gperf",
					"zoi:@core/icu",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/boost:dev",
					"zoi:@main/cppunit:dev",
					"zoi:@main/librevenge:dev",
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
					"zoi:@core/icu",
					"zoi:@core/libxml2",
					"zoi:@main/librevenge",
				},
			},
			dev = {
				required = {
					"zoi:@main/librevenge:dev",
					"zoi:@main/libvisio",
				},
			},
			docs = {},
		},
	},
})

local src = "libvisio-" .. version
local dev_files = { "usr/include", "usr/lib/libvisio-0.1.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libvisio/html" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -vfi]], { SRC = src })
	end)
end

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
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING.MPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make check, as Arch Linux's check()), then a staged
		-- conversion tool reporting the version it was built from.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libvisio-0.1.so.1"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/vsd2text" --version | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libvisio-0.1/libvisio/libvisio.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libvisio-0.1)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libvisio/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
