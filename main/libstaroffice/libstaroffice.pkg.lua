local version = ZOI.VERSION or "0.0.8"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"464132380a473c253cea303a4307314ebd76c0ab6b1801eddc63aa126f0de22d6d0266cb6b2ca4ca83102718bdf610d05d60f6a3535e456889cc645acd3f9eae"

-- StarOffice (.sdw, .sdc, .sda, ...) import, as Arch Linux builds it,
-- with the conversion tools and upstream's tests. Arch's
-- libstaroffice-doc (the Doxygen reference) is the docs sub-package.
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libstaroffice",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Import filter for old StarOffice documents",
	website = "https://github.com/fosnola/libstaroffice",
	git = "https://github.com/fosnola/libstaroffice",
	license = "LGPL-2.1-or-later OR MPL-2.0",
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
		main = { "sd2raw", "sd2svg", "sd2text", "sdc2csv", "sdw2html" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libstaroffice-0.0.so" },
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
			libs = { "libstaroffice-0.0.so.0" },
			hints = { dnf = "libstaroffice", pacman = "libstaroffice", apt = "libstaroffice-0.0-0" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"staroffice",
	},
	sources = {
		{
			url = "https://github.com/fosnola/libstaroffice/releases/download/" .. version .. "/libstaroffice-" .. version .. ".tar.xz",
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
					"zoi:@core/zlib",
					"zoi:@main/librevenge",
				},
			},
			dev = {
				required = {
					"zoi:@main/librevenge:dev",
					"zoi:@main/libstaroffice",
				},
			},
			docs = {},
		},
	},
})

local src = "libstaroffice-" .. version
local dev_files = { "usr/include", "usr/lib/libstaroffice-0.0.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libstaroffice/html" }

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

	zlicense(src .. "/COPYING.LGPL")
	zlicense(src .. "/COPYING.MPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make check, as Arch Linux's check()), then a staged
		-- conversion tool reporting the version it was built from.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libstaroffice-0.0.so.0"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/sd2text" -v | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libstaroffice-0.0/libstaroffice/libstaroffice.hxx"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libstaroffice-0.0)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libstaroffice/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
