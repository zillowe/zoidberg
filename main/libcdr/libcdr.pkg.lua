local version = ZOI.VERSION or "0.1.11"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"26112c5d134f212c48f428a4f9ebe38cefbfee4b9b2a8cfe01aaab260173bb774bfc7cdedbd611e433e908484d10feabff9c3471a5db31fa3283736f66f0a6f4"

-- CorelDRAW (CDR and CMX) import for LibreOffice and Inkscape, as Arch
-- Linux builds it: LittleCMS for colour profiles, ICU for text
-- encodings, the conversion tools, upstream's CppUnit tests (make -k
-- check, as Arch).
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libcdr",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "CorelDRAW file format import library",
	website = "https://wiki.documentfoundation.org/DLP/Libraries/libcdr",
	git = "https://git.libreoffice.org/libcdr",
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
		main = { "cdr2raw", "cdr2text", "cdr2xhtml", "cmx2raw", "cmx2text", "cmx2xhtml" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libcdr-0.1.so" },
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
			libs = { "libcdr-0.1.so.1" },
			hints = { dnf = "libcdr", pacman = "libcdr", apt = "libcdr-0.1-1" },
		},
	},
	tags = {
		"cpp",
		"library",
		"graphics",
		"coreldraw",
	},
	sources = {
		{
			url = "https://dev-www.libreoffice.org/src/libcdr/libcdr-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/icu",
					"zoi:@core/lcms2:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
					"zoi:@main/cppunit:dev",
					"zoi:@main/librevenge:dev",
					"zoi:@main/libwpg:dev",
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
					"zoi:@core/lcms2",
					"zoi:@core/zlib",
					"zoi:@main/librevenge",
				},
			},
			dev = {
				required = {
					"zoi:@main/libcdr",
					"zoi:@main/librevenge:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libcdr-" .. version
local dev_files = { "usr/include", "usr/lib/libcdr-0.1.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libcdr/html" }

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
		-- Upstream's tests (make -k check, as Arch Linux's check()), then a staged
		-- conversion tool reporting the version it was built from.
		main = [[
			make -C "$SRC" -k check
			test -e "$ROOT/usr/lib/libcdr-0.1.so.1"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cdr2text" --version | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libcdr-0.1/libcdr/libcdr.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libcdr-0.1)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libcdr/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
