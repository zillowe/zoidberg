local version = ZOI.VERSION or "3.9.14"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (with its configure script); the hash matches
-- Fedora's sources file (sha512, libdmapsharing4). Upstream signs nothing
-- (Arch Linux builds the git tag and runs autogen.sh).
local sha512 =
	"ff88b5836c3e3c1f818d8130d1289e7c3bb4c043d8d07c10d4d7c166dd1da2ed7d6bca12d0e8b62f2bf65be3d8605a668f2140ca3cafc16954d077b39f2334f9"

-- The DMAP protocols (DAAP music and DPAP photo sharing, as iTunes and
-- iPhoto use them) for GNOME, as Arch Linux builds libdmapsharing:
-- service discovery with Avahi, transcoding with GStreamer, HTTP with
-- libsoup 3, introspection data and the Vala API; without upstream's tests
-- and API reference, as in Arch Linux. Grilo's DMAP plugins use it.
-- Split into main (the library and typelib) and dev (headers, .so link,
-- pkg-config file, GIR and vapi).

local sources = {
	{
		url = "https://www.flyn.org/projects/libdmapsharing/libdmapsharing-" .. version .. ".tar.gz",
		sha512 = sha512,
	},
}

metadata({
	name = "libdmapsharing",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library that implements the DMAP family of protocols",
	website = "https://www.flyn.org/projects/libdmapsharing/index.html",
	git = "https://gitlab.gnome.org/GNOME/libdmapsharing",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "W. Michael Petullo and the libdmapsharing contributors",
		website = "https://gitlab.gnome.org/GNOME/libdmapsharing",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libdmapsharing-4.0.so" },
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
			libs = { "libdmapsharing-4.0.so.3" },
			hints = { dnf = "libdmapsharing4", pacman = "libdmapsharing" },
		},
	},
	tags = { "c", "library", "dmap", "daap", "multimedia", "gnome" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@core/zlib",
					"zoi:@main/avahi:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libsoup3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
					"zoi:@main/avahi",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/libsoup3",
				},
			},
			dev = {
				required = {
					-- its .pc file requires theirs
					"zoi:@core/glib2:devel",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/libdmapsharing",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libsoup3:dev",
				},
			},
		},
	},
})

local src = "libdmapsharing-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libdmapsharing-4.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--with-mdns=avahi",
			"--disable-static",
			"--disable-tests",
			"--disable-gtk-doc",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	-- The libtool archive, and the prebuilt API reference the tarball may
	-- install (Arch Linux ships none).
	sh.run([[rm -f "$ROOT/usr/lib/libdmapsharing-4.0.la"; rm -rf "$ROOT/usr/share/gtk-doc"]])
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
		-- The staged library: Avahi discovery and GStreamer transcoding
		-- linked in, the typelib loads its symbols.
		main = [[
			lib=$(ls "$ROOT"/usr/lib/libdmapsharing-4.0.so.* | head -1)
			readelf -d "$lib" | grep -q 'libavahi-client'
			readelf -d "$lib" | grep -q 'libgstreamer-1.0'
			readelf -d "$lib" | grep -q 'libsoup-3.0'
			test -s "$ROOT/usr/lib/girepository-1.0/Dmap-4.0.typelib"
		]],
		dev = [[
			test -d "$ROOT/usr/include/libdmapsharing-4.0/libdmapsharing"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libdmapsharing-4.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Dmap-4.0.gir"
			test -f "$ROOT/usr/share/vala/vapi/libdmapsharing-4.0.vapi"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
