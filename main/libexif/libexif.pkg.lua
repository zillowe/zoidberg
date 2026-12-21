local version = ZOI.VERSION or "0.6.26"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's PKGBUILD, Alpine Linux's APKBUILD and Fedora's
-- sources file (sha512); the release is also checked against its
-- signature, made with the key Arch Linux lists.
local sha512 =
	"e99d2de0566284d98547915d6661effd18a51fe1687d923e57bd2250551d3ee73587f7c8386d926e7ff21df06887bedae3e10b4441bf544f04f559c381e258fe"
-- Marcus Meissner (listed by Arch Linux).
local signing_keys = {
	"7C4AFD61D8AAE7570796A5172209D6902F969C95",
}

-- As Arch Linux builds it, from the release tarball (configure is already
-- generated, so autoreconf is not run). The API documentation (Doxygen) is
-- not built, as Arch Linux does not ship it either.
-- Split into main (libexif.so.12 and its translations) and dev (headers,
-- .so link and pkg-config file).

metadata({
	name = "libexif",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to parse an EXIF file and read the data from those tags",
	website = "https://libexif.github.io/",
	git = "https://github.com/libexif/libexif",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libexif contributors",
		website = "https://libexif.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libexif.so" },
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
			libs = { "libexif.so.12" },
			hints = { dnf = "libexif", pacman = "libexif", apt = "libexif12" },
		},
	},
	tags = { "c", "library", "image", "exif", "metadata" },
	sources = {
		{
			url = "https://github.com/libexif/libexif/releases/download/v"
				.. version
				.. "/libexif-"
				.. version
				.. ".tar.bz2",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/make",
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
					"zoi:@main/libexif",
				},
			},
		},
	},
})

local src = "libexif-" .. version
local dev_files = { "usr/include", "usr/lib/libexif.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-docs" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	sh.run([[rm -rf "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (they parse the EXIF test images in test/), then
		-- the staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libexif.so.12"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libexif/exif-data.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libexif)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
