local version = ZOI.VERSION or "0.1.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"f1c9c82de61618c04577e01950d4fae10c88702d00577a4d9505c3ebd3e6bd4e23e6bce9d6a70f23553ca3d8d5314046ea8428c0c3825f524ccd588a228684cd"

-- Microsoft Publisher import, as Arch Linux builds it, with the
-- conversion tools and the Doxygen reference. Upstream's tests: Arch runs
-- none, and the release has no test suite (make check builds nothing).
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libmspub",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Microsoft Publisher file format import library",
	website = "https://wiki.documentfoundation.org/DLP/Libraries/libmspub",
	git = "https://git.libreoffice.org/libmspub",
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
		main = { "pub2raw", "pub2xhtml" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libmspub-0.1.so" },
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
			libs = { "libmspub-0.1.so.1" },
			hints = { dnf = "libmspub", pacman = "libmspub", apt = "libmspub-0.1-1" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"publisher",
	},
	sources = {
		{
			url = "https://dev-www.libreoffice.org/src/libmspub/libmspub-" .. version .. ".tar.xz",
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
					"zoi:@core/icu",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
					"zoi:@main/librevenge:dev",
					"zoi:@main/libwpd:dev",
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
					"zoi:@core/zlib",
					"zoi:@main/librevenge",
					"zoi:@main/libwpd",
				},
			},
			dev = {
				required = {
					"zoi:@main/libmspub",
					"zoi:@main/librevenge:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libmspub-" .. version
local dev_files = { "usr/include", "usr/lib/libmspub-0.1.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libmspub/html" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -vfi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--with-docs" })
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
		-- No upstream tests, then a staged
		-- conversion tool reporting the version it was built from.
		main = [[
			test -e "$ROOT/usr/lib/libmspub-0.1.so.1"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/pub2raw" --version | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libmspub-0.1/libmspub/libmspub.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmspub-0.1)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libmspub/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
