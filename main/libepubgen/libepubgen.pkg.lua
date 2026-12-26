local version = ZOI.VERSION or "0.1.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"2cc4995a1fc0f7950fac40ad54fbe5678d0d3ed7dca8f2ff65ea93646067512782f06053efa16d267ec30c7836c66c962e50011a597a95152035a9825e61756a"

-- The EPUB writer of LibreOffice's EPUB export, as Arch Linux builds it,
-- with upstream's CppUnit tests (libxml2 reads the generated files back).
--
-- main: the library
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libepubgen",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "EPUB generator for librevenge",
	website = "https://sourceforge.net/projects/libepubgen/",
	git = "https://git.code.sf.net/p/libepubgen/code",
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
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libepubgen-0.1.so" },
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
			libs = { "libepubgen-0.1.so.1" },
			hints = { dnf = "libepubgen", pacman = "libepubgen", apt = "libepubgen-0.1-1" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"epub",
	},
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/project/libepubgen/libepubgen-" .. version .. "/libepubgen-" .. version .. ".tar.xz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/libepubgen/libepubgen-" .. version .. ".tar.xz/sha512/"
					.. sha512
					.. "/libepubgen-"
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
					"zoi:@core/pkgconf",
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
					"zoi:@main/librevenge",
				},
			},
			dev = {
				required = {
					"zoi:@main/libepubgen",
					"zoi:@main/librevenge:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libepubgen-" .. version
local dev_files = { "usr/include", "usr/lib/libepubgen-0.1.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libepubgen/html" }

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
		-- Upstream's tests (make check, as Arch Linux's check()), then the
		-- staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libepubgen-0.1.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libepubgen-0.1/libepubgen/libepubgen.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libepubgen-0.1)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libepubgen/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
