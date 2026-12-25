local version = ZOI.VERSION or "0.6.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"ab700e7f40726e4b027b2406f079da2746e9dd9e4a8324cab1c066b3aea6aa995f14fdaaf7260388f31abe3f8075cd9b7450585832179e48dcb17683bafd430b"
-- The API in the libraries' names (libcmis-0.6).
local api = version:match("^(%d+%.%d+)")

-- The CMIS (content management servers: Alfresco, Nuxeo, SharePoint) and
-- Google Drive / OneDrive client library behind LibreOffice's remote
-- files, as Arch Linux builds it: upstream's configure fix for Boost
-- include paths (patches/buildfix.patch, upstream commit e00b5b84, as
-- Arch and Fedora), the build system regenerated, warnings not fatal,
-- the cmis-client tool and its manual page (made with xmlto, as Fedora;
-- Arch uses docbook2x, which Zoidberg does not have), upstream's tests
-- (Arch ignores their result; they pass offline here, as Fedora runs
-- them).
--
-- main: libcmis-0.6, libcmis-c-0.6, cmis-client and its manual page
-- dev:  the headers, .so links and pkg-config files

metadata({
	name = "libcmis",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C/C++ client library for the CMIS protocol and cloud storage",
	website = "https://github.com/tdf/libcmis",
	git = "https://github.com/tdf/libcmis",
	license = "GPL-2.0-or-later OR LGPL-2.1-or-later OR MPL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The LibreOffice developers",
		website = "https://github.com/tdf/libcmis",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cmis-client" },
		dev = {},
	},
	sub_provides = {
		main = { "libcmis-" .. api .. ".so", "libcmis-c-" .. api .. ".so" },
		dev = {},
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
			libs = { "libcmis-" .. api .. ".so.6" },
			hints = { dnf = "libcmis", pacman = "libcmis", apt = "libcmis-0.6-6" },
		},
	},
	tags = { "cpp", "library", "cmis", "cloud-storage" },
	sources = {
		{
			url = "https://github.com/tdf/libcmis/releases/download/v"
				.. version
				.. "/libcmis-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/curl",
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/xmlto",
					"zoi:@main/boost:dev",
					"zoi:@main/cppunit:dev",
				},
			},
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
					"zoi:@core/libxml2",
					"zoi:@main/boost",
				},
			},
			dev = {
				required = {
					"zoi:@main/libcmis",
				},
			},
		},
	},
})

local src = "libcmis-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libcmis-" .. api .. ".so",
	"usr/lib/libcmis-c-" .. api .. ".so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/buildfix.patch"
			autoreconf -vfi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-werror", "DOCBOOK2MAN=xmlto man" })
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
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.GPL")
	zlicense(src .. "/COPYING.LGPL")
	zlicense(src .. "/COPYING.MPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (mock servers, no network; as Fedora's %check),
		-- then the staged client and its manual page.
		main = [[
			make -C "$SRC" check
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cmis-client" --help 2>&1 | grep -q 'url'
			ls "$ROOT"/usr/share/man/man1/cmis-client.1* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/libcmis-$API/libcmis/libcmis.hxx"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion "libcmis-$API")" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion "libcmis-c-$API")" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version, API = api })
	return true
end
