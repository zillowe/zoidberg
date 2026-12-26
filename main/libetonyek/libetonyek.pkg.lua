local version = ZOI.VERSION or "0.1.15"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"566c23af5f0f14c486b6765291e77a00797e305e89b3fcbad0d126d182a53f8400bc239af4c468d36a1cf457c1832bb8f608dfaeb050894f32aac6770b82209a"

-- Apple iWork (Keynote, Pages, Numbers) import, as Arch Linux builds it:
-- mdds 3 and GLM headers, liblangtag, the conversion tools, upstream's
-- CppUnit tests. Arch's libetonyek-doc (the Doxygen reference) is the
-- docs sub-package.
--
-- main: the library and the conversion tools
-- dev:  the headers, .so link and pkg-config file
-- docs: the Doxygen API reference

metadata({
	name = "libetonyek",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library and tools for reading and converting Apple Keynote, Pages and Numbers documents",
	website = "https://wiki.documentfoundation.org/DLP/Libraries/libetonyek",
	git = "https://git.libreoffice.org/libetonyek",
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
		main = { "key2raw", "key2text", "key2xhtml", "numbers2csv", "numbers2raw", "numbers2text", "pages2html", "pages2raw", "pages2text" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libetonyek-0.1.so" },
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
			libs = { "libetonyek-0.1.so.1" },
			hints = { dnf = "libetonyek", pacman = "libetonyek", apt = "libetonyek-0.1-1" },
		},
	},
	tags = {
		"cpp",
		"library",
		"document",
		"keynote",
	},
	sources = {
		{
			url = "https://dev-www.libreoffice.org/src/libetonyek/libetonyek-" .. version .. ".tar.xz",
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
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
					"zoi:@main/cppunit:dev",
					"zoi:@main/glm",
					"zoi:@main/liblangtag:dev",
					"zoi:@main/librevenge:dev",
					"zoi:@main/mdds",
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
					"zoi:@core/zlib",
					"zoi:@main/liblangtag",
					"zoi:@main/librevenge",
				},
			},
			dev = {
				required = {
					"zoi:@main/libetonyek",
					"zoi:@main/librevenge:dev",
					-- Its .pc files require these.
					"zoi:@main/liblangtag:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libetonyek-" .. version
local dev_files = { "usr/include", "usr/lib/libetonyek-0.1.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc/libetonyek/html" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -vfi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--with-mdds=3.0" })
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
			test -e "$ROOT/usr/lib/libetonyek-0.1.so.1"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/key2text" --version | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libetonyek-0.1/libetonyek/libetonyek.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libetonyek-0.1)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/libetonyek/html/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
