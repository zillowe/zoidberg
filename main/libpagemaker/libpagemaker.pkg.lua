local version = ZOI.VERSION or "0.0.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"956e3f2cceb8129d3e1802872b41c5b7c8efbca91828bea527057fd4f13362cecedadec3db3137d510c7b7930d36e452ec6b841d1c2ce5a705e781bf8209571d"

-- PageMaker import, as Arch Linux builds it, with the conversion tools
-- and upstream's tests.
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libpagemaker",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for importing Aldus/Adobe PageMaker documents",
	website = "https://wiki.documentfoundation.org/DLP/Libraries/libpagemaker",
	git = "https://git.libreoffice.org/libpagemaker",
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
		main = { "pmd2raw", "pmd2svg", "pmd2text" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libpagemaker-0.0.so" },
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
			libs = { "libpagemaker-0.0.so.0" },
			hints = { dnf = "libpagemaker", pacman = "libpagemaker", apt = "libpagemaker-0.0-0" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"pagemaker",
	},
	sources = {
		{
			url = "https://dev-www.libreoffice.org/src/libpagemaker/libpagemaker-" .. version .. ".tar.xz",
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
					"zoi:@main/librevenge",
				},
			},
			dev = {
				required = {
					"zoi:@main/libpagemaker",
					"zoi:@main/librevenge:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libpagemaker-" .. version
local dev_files = { "usr/include", "usr/lib/libpagemaker-0.0.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libpagemaker/html" }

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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make check, as Arch Linux's check()), then a staged
		-- conversion tool reporting the version it was built from.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libpagemaker-0.0.so.0"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/pmd2text" --version | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libpagemaker-0.0/libpagemaker/libpagemaker.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libpagemaker-0.0)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libpagemaker/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
