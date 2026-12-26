local version = ZOI.VERSION or "0.10.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"df14f11e885a583218afdb0aafe8a15d01890289af8b316cd1d225e4a83996c82907fbfdde83257dc71d99bfbc5b21b2c96536f5a783748388659155dbdb8949"

-- WordPerfect document import, as Arch Linux builds it: Arch's patch for
-- GCC 11 (patches/), the build system regenerated, libgsf for OLE2
-- streams, the conversion tools (wpd2html, wpd2raw, wpd2text), upstream's
-- tests.
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libwpd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for importing WordPerfect documents",
	website = "https://libwpd.sourceforge.net/",
	git = "https://git.code.sf.net/p/libwpd/code",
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
		main = { "wpd2html", "wpd2raw", "wpd2text" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libwpd-0.10.so" },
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
			libs = { "libwpd-0.10.so.10" },
			hints = { dnf = "libwpd", pacman = "libwpd", apt = "libwpd-0.10-10" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"office",
		"wordperfect",
	},
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/project/libwpd/libwpd/libwpd-" .. version .. "/libwpd-" .. version .. ".tar.xz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/libwpd/libwpd-" .. version .. ".tar.xz/sha512/"
					.. sha512
					.. "/libwpd-"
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/boost:dev",
					"zoi:@main/libgsf:dev",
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
					"zoi:@main/librevenge:dev",
					"zoi:@main/libwpd",
				},
			},
			docs = {},
		},
	},
})

local src = "libwpd-" .. version
local dev_files = { "usr/include", "usr/lib/libwpd-0.10.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libwpd/html" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/libwpd-gcc11.patch"
			autoreconf -vfi
		]],
			{ SRC = src }
		)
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
			test -e "$ROOT/usr/lib/libwpd-0.10.so.10"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/wpd2text" --version | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libwpd-0.10/libwpd/libwpd.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libwpd-0.10)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libwpd/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
