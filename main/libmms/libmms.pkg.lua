local version = ZOI.VERSION or "0.6.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's sha512sums,
-- Fedora's sources file and Gentoo's Manifest. Upstream signs nothing.
local sha512 =
	"9771c697515f5232eaeaff79e68fe15e34d8aa38aa5d3d68525216357223f314c544d71b5fe18d79a77682f41b1b5d9fb5e7c3c99d0cba5723d2e3de31faec96"

-- libmms, a client library for Microsoft's old MMS streaming protocol, as
-- Arch Linux builds it: shared only, with Arch's patch (patches/) that drops
-- a stale GLib requirement from the pkg-config file. main/libmediainfo
-- reads mms:// URLs with it.
--   main: libmms.so.0
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "libmms",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "MMS stream protocol library",
	website = "https://sourceforge.net/projects/libmms/",
	git = "https://git.code.sf.net/p/libmms/code",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libmms developers",
		website = "https://sourceforge.net/projects/libmms/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libmms.so" },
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
			libs = { "libmms.so.0" },
			hints = { dnf = "libmms", pacman = "libmms", apt = "libmms0" },
		},
	},
	tags = { "c", "library", "network", "streaming" },
	sources = {
		{
			url = {
				"https://download.sourceforge.net/libmms/libmms-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/0f/libmms-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libmms",
				},
			},
		},
	},
})

local src = "libmms-" .. version
local dev_files = { "usr/include", "usr/lib/libmms.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/libmms-Remove-requires-glib2.0.patch"
			cd "$SRC" && autoreconf -vfi
		]], { SRC = src })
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
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No upstream tests (nor in Arch Linux): the staged library's
		-- soname and API.
		main = [[
			readelf -d "$ROOT/usr/lib/libmms.so.0" | grep -q 'SONAME.*libmms.so.0'
			readelf -Ws --dyn-syms "$ROOT/usr/lib/libmms.so.0" | grep -q ' mmsx_connect$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libmms/mmsx.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmms)" = "$VER"
			! grep -q glib "$ROOT/usr/lib/pkgconfig/libmms.pc"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
