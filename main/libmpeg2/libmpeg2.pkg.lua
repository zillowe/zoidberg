local version = ZOI.VERSION or "0.5.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest (Arch
-- Linux fetches the same release from VideoLAN's mirror). Upstream
-- publishes no signature.
local sha512 =
	"3648a2b3d7e2056d5adb328acd2fb983a1fa9a05ccb6f9388cc686c819445421811f42e8439418a0491a13080977f074a0d8bf8fa6bc101ff245ddea65a46fbc"

-- As Arch Linux builds it: the build system regenerated, libmpeg2 and
-- libmpeg2convert, mpeg2dec and the extract and corrupt tools, without the
-- X11 and SDL video outputs (Arch has neither in its dependencies). main
-- has the libraries and tools; dev the headers, .so links and pkg-config
-- files.

metadata({
	name = "libmpeg2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for decoding MPEG-1 and MPEG-2 video streams",
	website = "https://libmpeg2.sourceforge.io/",
	git = "https://code.videolan.org/videolan/libmpeg2",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aaron Holtzman, Michel Lespinasse and the libmpeg2 developers",
		website = "https://libmpeg2.sourceforge.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "corrupt_mpeg2", "extract_mpeg2", "mpeg2dec" },
		dev = {},
	},
	sub_provides = {
		main = { "libmpeg2.so", "libmpeg2convert.so" },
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
			libs = { "libmpeg2.so.0" },
			hints = { dnf = "libmpeg2", pacman = "libmpeg2", apt = "libmpeg2-4" },
		},
	},
	tags = {
		"c",
		"library",
		"video",
		"codec",
	},
	sources = {
		{
			url = {
				"https://libmpeg2.sourceforge.net/files/libmpeg2-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/b4/libmpeg2-" .. version .. ".tar.gz",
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
					"zoi:@main/libmpeg2",
				},
			},
		},
	},
})

local src = "libmpeg2-" .. version
local dev_files = { "usr/include", "usr/lib/libmpeg2*.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-sdl",
			"--without-x",
			"--disable-static",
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
		-- Upstream's checks (the IDCT and motion compensation against the
		-- C reference), then the staged library and tools.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libmpeg2.so.0"
			test -e "$ROOT/usr/lib/libmpeg2convert.so.0"
			test -x "$ROOT/usr/bin/mpeg2dec"
		]],
		dev = [[
			test -f "$ROOT/usr/include/mpeg2dec/mpeg2.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmpeg2)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
