local version = ZOI.VERSION or "0.1.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"ac0b77b8324411813bccc9ff0498cee4a582188fc8b4468975cffe87dc7d556bc24811344282e143406c74014531caf09e8cb0c5175b7d004f92601c29ac0ba0"

-- E-book (FictionBook 2, PalmDoc, Plucker, eReader, TealDoc, LRF, ...)
-- import, as Arch Linux builds it: liblangtag for language tags, the
-- conversion tools, upstream's CppUnit tests.
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libe-book",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for importing reflowable e-book formats",
	website = "https://sourceforge.net/projects/libebook/",
	git = "https://git.code.sf.net/p/libebook/code",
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
		main = { "ebook2html", "ebook2raw", "ebook2text" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libe-book-0.1.so" },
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
			libs = { "libe-book-0.1.so.1" },
			hints = { dnf = "libe-book", pacman = "libe-book", apt = "libe-book-0.1-1" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"ebook",
	},
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/project/libebook/libe-book-" .. version .. "/libe-book-" .. version .. ".tar.xz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/libe-book/libe-book-" .. version .. ".tar.xz/sha512/"
					.. sha512
					.. "/libe-book-"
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
					"zoi:@core/gperf",
					"zoi:@core/icu",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
					"zoi:@main/cppunit:dev",
					"zoi:@main/liblangtag:dev",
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
					"zoi:@core/libxml2",
					"zoi:@core/zlib",
					"zoi:@main/liblangtag",
					"zoi:@main/librevenge",
				},
			},
			dev = {
				required = {
					"zoi:@main/libe-book",
					"zoi:@main/librevenge:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libe-book-" .. version
local dev_files = { "usr/include", "usr/lib/libe-book-0.1.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libe-book/html" }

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
			test -e "$ROOT/usr/lib/libe-book-0.1.so.1"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/ebook2text" --version | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libe-book-0.1/libe-book/libe-book.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libe-book-0.1)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libe-book/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
