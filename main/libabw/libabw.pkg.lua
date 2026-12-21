local version = ZOI.VERSION or "0.1.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"e68627a08522e512382e79357500d3b299beac72f40050efaeb5e64bea973af9c0c9f6a3ac298efbaadc23673ff5580bb59404a354e51f56b05a6e7e22f75f5e"

-- AbiWord document import, as Arch Linux builds it, with the conversion
-- tools and upstream's tests (make -k check, as Arch).
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libabw",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library that parses the file format of AbiWord documents",
	website = "https://wiki.documentfoundation.org/DLP/Libraries/libabw",
	git = "https://git.libreoffice.org/libabw",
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
		main = { "abw2html", "abw2raw", "abw2text" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libabw-0.1.so" },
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
			libs = { "libabw-0.1.so.1" },
			hints = { dnf = "libabw", pacman = "libabw", apt = "libabw-0.1-1" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"abiword",
	},
	sources = {
		{
			url = "https://dev-www.libreoffice.org/src/libabw/libabw-" .. version .. ".tar.xz",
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
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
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
					"zoi:@core/libxml2",
					"zoi:@core/zlib",
					"zoi:@main/librevenge",
				},
			},
			dev = {
				required = {
					"zoi:@main/libabw",
					"zoi:@main/librevenge:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libabw-" .. version
local dev_files = { "usr/include", "usr/lib/libabw-0.1.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libabw/html" }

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
		-- Upstream's tests (make -k check, as Arch Linux's check()), then a staged
		-- conversion tool reporting the version it was built from.
		main = [[
			make -C "$SRC" -k check
			test -e "$ROOT/usr/lib/libabw-0.1.so.1"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/abw2text" --version | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libabw-0.1/libabw/libabw.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libabw-0.1)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libabw/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
