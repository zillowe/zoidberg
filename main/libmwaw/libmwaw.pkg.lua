local version = ZOI.VERSION or "0.3.23"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"d03c7823ba89d81a72caa241a3589f44444a9379e4514aec40a42e0bab11fbe37c058dd220993d8cdf0bbad4b578998fec4697fa58e3b18dbd100491848442ba"

-- Old Macintosh documents (ClarisWorks, MacWrite, WriteNow, MacDraw, ...)
-- import, as Arch Linux builds it, with the conversion tools and
-- upstream's tests. Arch's libmwaw-docs (the Doxygen reference) is the
-- docs sub-package.
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libmwaw",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Import library for old Macintosh text, drawing and spreadsheet documents",
	website = "https://sourceforge.net/projects/libmwaw/",
	git = "https://git.code.sf.net/p/libmwaw/libmwaw",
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
		main = { "mwaw2csv", "mwaw2html", "mwaw2raw", "mwaw2svg", "mwaw2text", "mwawFile", "mwawZip" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libmwaw-0.3.so" },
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
			libs = { "libmwaw-0.3.so.3" },
			hints = { dnf = "libmwaw", pacman = "libmwaw", apt = "libmwaw-0.3-3" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"macintosh",
	},
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/project/libmwaw/libmwaw/libmwaw-" .. version .. "/libmwaw-" .. version .. ".tar.xz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/libmwaw/libmwaw-" .. version .. ".tar.xz/sha512/"
					.. sha512
					.. "/libmwaw-"
					.. version
					.. ".tar.xz",
			},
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
					"zoi:@main/libmwaw",
					"zoi:@main/librevenge:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libmwaw-" .. version
local dev_files = { "usr/include", "usr/lib/libmwaw-0.3.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libmwaw/html" }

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
			test -e "$ROOT/usr/lib/libmwaw-0.3.so.3"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/mwaw2text" -v | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libmwaw-0.3/libmwaw/libmwaw.hxx"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmwaw-0.3)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libmwaw/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
