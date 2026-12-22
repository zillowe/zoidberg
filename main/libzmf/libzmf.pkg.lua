local version = ZOI.VERSION or "0.0.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"be7702a6ff867d36cfcff2643da36e02c8331b272eda57bb73f3397fdf1ab037496ce4585ff5b5613230236d40ac42bd1f950a1ab9185a06c6e819c739db86fd"

-- Zoner Callisto/Draw import, as Arch Linux builds it, with the
-- conversion tools and upstream's CppUnit tests.
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libzmf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for importing Zoner drawing and bitmap files",
	website = "https://wiki.documentfoundation.org/DLP/Libraries/libzmf",
	git = "https://git.libreoffice.org/libzmf",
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
		main = { "zmf2raw", "zmf2svg" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libzmf-0.0.so" },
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
			libs = { "libzmf-0.0.so.0" },
			hints = { dnf = "libzmf", pacman = "libzmf", apt = "libzmf-0.0-0" },
		},
	},
	tags = {
		"cpp",
		"library",
		"graphics",
		"zoner",
	},
	sources = {
		{
			url = "https://dev-www.libreoffice.org/src/libzmf/libzmf-" .. version .. ".tar.xz",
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
					"zoi:@core/libpng",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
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
					"zoi:@core/libpng",
					"zoi:@core/zlib",
					"zoi:@main/librevenge",
				},
			},
			dev = {
				required = {
					"zoi:@main/librevenge:dev",
					"zoi:@main/libzmf",
				},
			},
			docs = {},
		},
	},
})

local src = "libzmf-" .. version
local dev_files = { "usr/include", "usr/lib/libzmf-0.0.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libzmf/html" }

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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make check, as Arch Linux's check()), then a staged
		-- conversion tool reporting the version it was built from.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libzmf-0.0.so.0"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/zmf2raw" --version | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libzmf-0.0/libzmf/libzmf.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libzmf-0.0)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libzmf/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
