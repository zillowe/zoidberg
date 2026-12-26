local version = ZOI.VERSION or "0.3.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"b18fc779f4a563a9ef0f5e758be7fed5b77cde6790d8a1d36441d2aadbb75e681f6598c704f961944ab1ec07da88915f194f01e14cf76bd99727ca1e9ee72d68"

-- WordPerfect Graphics import, as Arch Linux builds it, with the
-- conversion tools (wpg2raw, wpg2svg and the wpg2svgbatch.pl script, hence
-- Perl at run time) and upstream's tests.
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libwpg",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for importing and converting WordPerfect Graphics images",
	website = "https://libwpg.sourceforge.net/",
	git = "https://git.code.sf.net/p/libwpg/code",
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
		main = { "wpg2raw", "wpg2svg", "wpg2svgbatch.pl" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libwpg-0.3.so" },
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
			libs = { "libwpg-0.3.so.3" },
			hints = { dnf = "libwpg", pacman = "libwpg", apt = "libwpg-0.3-3" },
		},
	},
	tags = {
		"cpp",
		"library",
		"graphics",
		"wordperfect",
	},
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/project/libwpg/libwpg/libwpg-" .. version .. "/libwpg-" .. version .. ".tar.xz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/libwpg/libwpg-" .. version .. ".tar.xz/sha512/"
					.. sha512
					.. "/libwpg-"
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
					"zoi:@main/boost:dev",
					"zoi:@main/librevenge:dev",
					"zoi:@main/libwpd:dev",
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
					"zoi:@core/perl",
					"zoi:@main/librevenge",
					"zoi:@main/libwpd",
				},
			},
			dev = {
				required = {
					"zoi:@main/librevenge:dev",
					"zoi:@main/libwpd:dev",
					"zoi:@main/libwpg",
				},
			},
			docs = {},
		},
	},
})

local src = "libwpg-" .. version
local dev_files = { "usr/include", "usr/lib/libwpg-0.3.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libwpg/html" }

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
		-- Upstream's tests (make check, as Arch Linux's check()), then the
		-- staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libwpg-0.3.so.3"
			test -x "$ROOT/usr/bin/wpg2raw"
			test -x "$ROOT/usr/bin/wpg2svg"
			test -x "$ROOT/usr/bin/wpg2svgbatch.pl"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libwpg-0.3/libwpg/libwpg.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libwpg-0.3)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libwpg/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
