local version = ZOI.VERSION or "2.4.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest. Arch
-- Linux builds the git tag with its submodules (which the tarball carries).
-- Upstream publishes no signature.
local sha512 =
	"e8478cdbf9a27674c16a7b620d1576f2e31a47262b8e29b314d0f46d4e5be24b9a29790b7b226f48939bc34cacf5734fae0aa5686c7ed5879cdbd827ff8e0339"

-- As Arch Linux builds it: Ogg Vorbis, Theora, Speex and Opus streams and
-- TLS through OpenSSL, the shout tool. main has libshout and shout; dev the
-- headers, .so link, pkg-config file and the m4 macro.

metadata({
	name = "libshout",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for streaming audio to Icecast and SHOUTcast servers",
	website = "https://www.icecast.org/",
	git = "https://gitlab.xiph.org/xiph/icecast-libshout",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Xiph.Org Foundation and the Icecast developers",
		website = "https://www.icecast.org/",
	},
	-- main: libshout.so.3 and shout
	-- dev: the headers, libshout.so, pkg-config file and shout.m4
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "shout" },
		dev = {},
	},
	sub_provides = {
		main = { "libshout.so" },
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
			libs = { "libshout.so.3" },
			hints = { dnf = "libshout", pacman = "libshout", apt = "libshout3" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"streaming",
		"xiph",
	},
	sources = {
		{
			url = "https://downloads.xiph.org/releases/libshout/libshout-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libogg:dev",
					"zoi:@core/libtheora:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/speex:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libogg",
					"zoi:@core/libtheora",
					"zoi:@core/libvorbis",
					"zoi:@core/openssl",
					"zoi:@core/speex",
				},
			},
			dev = {
				required = {
					"zoi:@core/libogg:dev",
					"zoi:@core/libtheora:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/speex:dev",
					"zoi:@main/libshout",
				},
			},
		},
	},
})

local src = "libshout-" .. version
local dev_files = { "usr/include", "usr/lib/libshout.so", "usr/lib/pkgconfig", "usr/share/aclocal" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--disable-examples",
		})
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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's checks, then the staged library's version and TLS
		-- support.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libshout.so.3"
			readelf -d "$ROOT/usr/lib/libshout.so.3" | grep -q 'libssl'
			test -x "$ROOT/usr/bin/shout"
		]],
		dev = [[
			test -f "$ROOT/usr/include/shout/shout.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion shout)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
