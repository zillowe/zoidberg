local version = ZOI.VERSION or "2.2.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest and
-- Fedora's sources file. Upstream publishes no signature.
local sha512 =
	"4d7f4dcf56a0e6079025bf0221ee632d91c4cc635a8c7eb9ddf3f7b86ad7250415c6dc4fd4113081920bc9c8fdc2552b8a3aaf896bf5a778acfacb15c7ded830"

-- As Arch Linux builds it: Arch's GCC 15 fix (patches/), the build system
-- regenerated, libdv, JPEG and PNG support, without the SDL, GTK, X11 and
-- QuickTime parts (none are in Arch Linux's dependencies). GStreamer's
-- mpeg2enc and mplex elements use its libraries. main has the tools,
-- libraries and manual pages; dev the headers, .so links and pkg-config
-- files.

metadata({
	name = "mjpegtools",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools and libraries for recording, editing and MPEG-encoding MJPEG video",
	website = "https://mjpeg.sourceforge.io/",
	git = "https://sourceforge.net/projects/mjpeg/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The MJPEG Tools team",
		website = "https://mjpeg.sourceforge.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "jpeg2yuv", "lav2yuv", "mp2enc", "mpeg2enc", "mplex", "png2yuv", "y4mscaler", "yuvdenoise" },
		dev = {},
	},
	sub_provides = {
		main = { "libmjpegutils.so", "libmpeg2encpp.so", "libmplex2.so" },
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
			commands = { "mpeg2enc", "mplex" },
			hints = { dnf = "mjpegtools", pacman = "mjpegtools", apt = "mjpegtools" },
		},
	},
	tags = {
		"c++",
		"cli",
		"library",
		"video",
		"mpeg",
	},
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/mjpeg/mjpegtools-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/74/mjpegtools-" .. version .. ".tar.gz",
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
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/libdv:dev",
				},
			},
		},
	},
	test = {
		required = {
			-- writes the test frames
			"zoi:@core/python",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@main/libdv",
				},
			},
			dev = {
				required = {
					"zoi:@main/mjpegtools",
				},
			},
		},
	},
})

local src = "mjpegtools-" .. version
local dev_files = { "usr/include", "usr/lib/lib*.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			patch -Np2 -i "$PKGLUADIR/patches/mjpegtools-2.2.1-gcc15.patch"
			autoreconf -fiv
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--without-gtk",
			"--without-libsdl",
			"--without-sdlgfx",
			"--without-libquicktime",
			"--without-dga",
			"--without-x",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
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
		-- Upstream's checks, then an MPEG-2 encode of generated frames
		-- (png2yuv, mpeg2enc) through the staged libraries.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			python3 - <<'EOF'
import struct, zlib
def png(path, w, h, shade):
    raw = b"".join(b"\0" + b"".join(bytes([shade, x & 255, y & 255]) for x in range(w)) for y in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
for i in range(5):
    png("f%02d.png" % i, 176, 144, i * 40)
EOF
			"$ROOT/usr/bin/png2yuv" -f 25 -I p -j f%02d.png -n 5 > t.y4m
			"$ROOT/usr/bin/mpeg2enc" -f 1 -o t.m1v < t.y4m
			test -s t.m1v
			rm f0*.png t.y4m t.m1v
		]],
		dev = [[
			test -f "$ROOT/usr/include/mjpegtools/mjpeg_types.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion mjpegtools)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
