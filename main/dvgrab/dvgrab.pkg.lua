local version = ZOI.VERSION or "3.5.2"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux downloads it; the
-- hash is the sha256 Arch Linux's PKGBUILD pins. Upstream signs nothing.
local sha256 = "c56301a9d1de4ae6f8bfb7402865eea935079240ce98dcc8dc84a4a4c6ef5824"

-- dvgrab, which captures DV and HDV video from a camcorder over FireWire
-- (IEEE 1394) and saves it as raw DV, DV AVI, MPEG-2 TS or JPEG frames, as
-- Arch Linux builds it: libraw1394, libavc1394 (camera control),
-- libiec61883, libdv and libjpeg-turbo (JPEG output). Arch regenerates the
-- build system (autoreconf), as the tag archive has none. QuickTime output
-- (libquicktime, not packaged) is off, as in Arch Linux's build, which does
-- not have it either. Kdenlive (@main/kde/kdenlive) captures from FireWire
-- with it. No test suite (it needs a camera): test() runs the staged tool.

metadata({
	name = "dvgrab",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Saves audio and video data from an IEEE 1394 (FireWire) digital source",
	website = "https://github.com/ddennedy/dvgrab",
	git = "https://github.com/ddennedy/dvgrab",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dan Dennedy and the Kino developers",
		website = "https://github.com/ddennedy",
	},
	bins = { "dvgrab" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "dvgrab" },
		hints = { dnf = "dvgrab", pacman = "dvgrab", apt = "dvgrab" },
	},
	tags = { "c++", "cli", "video", "firewire", "capture" },
	sources = {
		{
			url = "https://github.com/ddennedy/dvgrab/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "dvgrab-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/libavc1394:dev",
					"zoi:@core/libiec61883:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libraw1394:dev",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/libdv:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libavc1394",
			"zoi:@core/libiec61883",
			"zoi:@core/libjpeg-turbo",
			"zoi:@core/libraw1394",
			"zoi:@main/libdv",
		},
	},
})

local src = "dvgrab-" .. version

function prepare()
	sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--with-libdv", "--with-libjpeg", "--without-libquicktime" })
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged tool's version and its links (no camera here).
	sh.run(
		[[
		"$ROOT/usr/bin/dvgrab" --version 2>&1 | grep -qx "dvgrab $VER"
		for lib in libraw1394 libavc1394 libiec61883 libdv libjpeg; do
			readelf -d "$ROOT/usr/bin/dvgrab" | grep -q "$lib"
		done
		test -f "$ROOT/usr/share/man/man1/dvgrab.1"
	]],
		{ VER = version }
	)
	return true
end
