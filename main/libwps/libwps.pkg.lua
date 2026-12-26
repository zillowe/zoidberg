local version = ZOI.VERSION or "0.4.15"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"d23d7f9705e211705f9745a591d86f054454b2433cf4b6c7545fa69209576d1008574187cb028fd5f45f1569066fc8ae7d361c15b10fc65412925670c69d9268"

-- Microsoft Works (and Lotus, Quattro Pro, ...) import, as Arch Linux
-- builds it, with the conversion tools and upstream's tests. Arch's
-- libwps-doc (the Doxygen reference) is the docs sub-package.
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libwps",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Import filter library for Microsoft Works documents and spreadsheets",
	website = "https://sourceforge.net/projects/libwps/",
	git = "https://git.code.sf.net/p/libwps/code",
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
		main = { "wks2csv", "wks2raw", "wks2text", "wps2html", "wps2raw", "wps2text" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libwps-0.4.so" },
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
			libs = { "libwps-0.4.so.4" },
			hints = { dnf = "libwps", pacman = "libwps", apt = "libwps-0.4-4" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"office",
		"works",
	},
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/project/libwps/libwps/libwps-" .. version .. "/libwps-" .. version .. ".tar.xz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/libwps/libwps-" .. version .. ".tar.xz/sha512/"
					.. sha512
					.. "/libwps-"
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
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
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
					"zoi:@main/libwps",
				},
			},
			docs = {},
		},
	},
})

local src = "libwps-" .. version
local dev_files = { "usr/include", "usr/lib/libwps-0.4.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libwps/html" }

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
			test -e "$ROOT/usr/lib/libwps-0.4.so.4"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/wps2text" -v | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libwps-0.4/libwps/libwps.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libwps-0.4)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libwps/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
