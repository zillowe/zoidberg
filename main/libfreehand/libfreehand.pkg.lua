local version = ZOI.VERSION or "0.1.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"bb6bf9e1aacaf07d22ae5bf76ceaaf7c9ef6be81162cf51df36e071b05226956946c2f61c6298c1ee6d49116e111bcd3ff4e2c4bd12fd452a14938975fed153c"

-- FreeHand import, as Arch Linux builds it: LittleCMS for colours, the
-- conversion tools, upstream's CppUnit tests.
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libfreehand",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for importing Aldus/Macromedia/Adobe FreeHand documents",
	website = "https://wiki.documentfoundation.org/DLP/Libraries/libfreehand",
	git = "https://git.libreoffice.org/libfreehand",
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
		main = { "fh2raw", "fh2svg", "fh2text" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libfreehand-0.1.so" },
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
			libs = { "libfreehand-0.1.so.1" },
			hints = { dnf = "libfreehand", pacman = "libfreehand", apt = "libfreehand-0.1-1" },
		},
	},
	tags = {
		"cpp",
		"library",
		"graphics",
		"freehand",
	},
	sources = {
		{
			url = "https://dev-www.libreoffice.org/src/libfreehand/libfreehand-" .. version .. ".tar.xz",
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
					"zoi:@core/lcms2:dev",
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
					"zoi:@core/lcms2",
					"zoi:@core/zlib",
					"zoi:@main/librevenge",
				},
			},
			dev = {
				required = {
					"zoi:@main/libfreehand",
					"zoi:@main/librevenge:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libfreehand-" .. version
local dev_files = { "usr/include", "usr/lib/libfreehand-0.1.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libfreehand/html" }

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
			test -e "$ROOT/usr/lib/libfreehand-0.1.so.1"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/fh2text" --version | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libfreehand-0.1/libfreehand/libfreehand.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libfreehand-0.1)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libfreehand/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
