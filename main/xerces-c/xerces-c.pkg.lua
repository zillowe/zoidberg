local version = ZOI.VERSION or "3.3.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball, checked against its signature with the key of the
-- release manager, Scott Cantor (from the project's KEYS file). The hash
-- matches Fedora's sources file and Gentoo's Manifest.
local sha512 =
	"8d4dc27a6c97d04703e60a5473163e2616ae68f0917ce11a621a60221970ab599c5f3085eb07a70e545394022ef5029997028e9b5747d4048c541ff75fe92ec1"
local signing_keys = { "DCAA15007BED9DE690CD9523378B845402277962" }

-- Apache Xerces-C++, the validating XML parser, as Arch Linux builds it
-- (ICU for text, curl for the network), without its example programs,
-- which Arch installs into /usr/bin. FreeCAD (@main/freecad) uses it.
--   main: the library
--   dev:  the headers, the .so link and the pkg-config file

metadata({
	name = "xerces-c",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Validating XML parser library for C++",
	website = "https://xerces.apache.org/xerces-c/",
	git = "https://github.com/apache/xerces-c",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Apache Software Foundation",
		website = "https://www.apache.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libxerces-c.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libxerces-c-3.3.so" },
				hints = { dnf = "xerces-c", pacman = "xerces-c", apt = "libxerces-c3.3" },
		},
	},
	tags = { "c++", "library", "xml" },
	sources = {
		{
			url = "https://archive.apache.org/dist/xerces/c/3/sources/xerces-c-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/icu",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/icu",
				},
			},
			dev = {
				required = {
					"zoi:@main/xerces-c",
				},
			},
		},
	},
})

local src = "xerces-c-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libxerces-c.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--disable-static",
			"--enable-netaccessor-curl",
			"--enable-transcoder-icu",
			"--enable-msgloader-inmemory",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	-- The example programs, and libtool's archive.
	sh.run([[
		rm -r "$ROOT/usr/bin"
		rm -f "$ROOT"/usr/lib/*.la
	]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- An example program parses upstream's example document with the
		-- library that was built; then the staged library's soname.
		main = [[
			"$SRC/samples/SAXCount" "$SRC/samples/data/personal.xml" | grep -q '37 elems'
			readelf -d "$ROOT/usr/lib/libxerces-c-3.3.so" | grep -q 'SONAME.*libxerces-c-3\.3\.so'
			test ! -e "$ROOT/usr/bin"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/xercesc/sax2/SAX2XMLReader.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion xerces-c)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version, SRC = src })
	return true
end
