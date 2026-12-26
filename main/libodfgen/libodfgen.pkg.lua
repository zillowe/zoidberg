local version = ZOI.VERSION or "0.1.9"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"21e36a1473c74fb4d833b6fda46e7334e2d82b0f79ab1fe3ec49030070801782aa0849b766510cb21836e339162baca3cff474418c77f8a9ce7297a83f78a9ee"

-- The OpenDocument generator of the Document Liberation Project's
-- filters (writerperfect and the *2odf tools use it), as Arch Linux
-- builds it: Arch's patch for missing includes (patches/), the build
-- system regenerated, libwpg and libetonyek for the tests' converters,
-- upstream's tests.
--
-- main: the library
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libodfgen",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for generating documents in the OpenDocument Format",
	website = "https://sourceforge.net/p/libwpd/wiki/libodfgen/",
	git = "https://git.code.sf.net/p/libwpd/libodfgen",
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
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libodfgen-0.1.so" },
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
			libs = { "libodfgen-0.1.so.1" },
			hints = { dnf = "libodfgen", pacman = "libodfgen", apt = "libodfgen-0.1-1" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"opendocument",
	},
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/project/libwpd/libodfgen/libodfgen-" .. version .. "/libodfgen-" .. version .. ".tar.xz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/libodfgen/libodfgen-" .. version .. ".tar.xz/sha512/"
					.. sha512
					.. "/libodfgen-"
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
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/libetonyek:dev",
					"zoi:@main/librevenge:dev",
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
					"zoi:@core/libxml2",
					"zoi:@main/librevenge",
				},
			},
			dev = {
				required = {
					"zoi:@main/libodfgen",
					"zoi:@main/librevenge:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libodfgen-" .. version
local dev_files = { "usr/include", "usr/lib/libodfgen-0.1.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libodfgen/html" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/includes.patch"
			autoreconf -vfi
		]],
			{ SRC = src }
		)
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
			test -e "$ROOT/usr/lib/libodfgen-0.1.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libodfgen-0.1/libodfgen/libodfgen.hxx"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libodfgen-0.1)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libodfgen/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
