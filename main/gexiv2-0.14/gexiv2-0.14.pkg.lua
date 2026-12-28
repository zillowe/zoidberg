local version = ZOI.VERSION or "0.14.7"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; its sha256 is the one GNOME lists next to it.
-- GNOME publishes no signature for it.
local sha512 =
	"c366bea99d0a9199944989d85512c3eb163f16ebfccb98b877311241e300f50ad57c0ac08f18f77bbdbd0fc41f18caed24f9645d6f888146200a18bca14a7fd5"

-- As Arch Linux's libgexiv2: gexiv2 0.14 for GIMP, which refuses 0.15 and
-- later, next to the current one (@main/gexiv2). All names differ from that
-- one's: libgexiv2.so.2 and GExiv2-0.10 here, libgexiv2-0.16.so.4 and
-- GExiv2-0.16 there, so both can be installed, their dev sub-packages too.
-- The Python overrides are shared: they are in @main/gexiv2 only.
--
-- This can go when GIMP builds with a newer gexiv2 (upstream's issue 16435 and
-- merge request 3077, planned for GIMP 3.2.10): gexiv2_maxver in its
-- meson.build. Only @main/gimp uses it.
metadata({
	name = "gexiv2-0.14",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GObject-based wrapper around the Exiv2 library; Version 0.14 for GIMP",
	website = "https://gitlab.gnome.org/GNOME/gexiv2",
	git = "https://gitlab.gnome.org/GNOME/gexiv2",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jens Georg and the gexiv2 contributors",
		website = "https://gitlab.gnome.org/GNOME/gexiv2",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgexiv2.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libgexiv2.so.2" },
			hints = { pacman = "libgexiv2" },
		},
	},
	tags = { "c++", "library", "image", "metadata", "glib", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gexiv2/0.14/gexiv2-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gexiv2/0.14/gexiv2-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/vala",
					"zoi:@main/exiv2:dev",
				},
			},
		},
	},
	test = {
		required = {
			-- test() compares the file names with this one's.
			"zoi:@main/gexiv2",
			"zoi:@main/gexiv2:dev",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/exiv2",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/exiv2:dev",
					"zoi:@main/gexiv2-0.14",
				},
			},
		},
	},
})

local src = "gexiv2-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgexiv2.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dgtk_doc=false",
			"-Dtests=true",
			"-Dpython3=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libgexiv2.so.2"
			test -s "$ROOT/usr/lib/girepository-1.0/GExiv2-0.10.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gexiv2/gexiv2.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gexiv2)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GExiv2-0.10.gir"
			test -s "$ROOT/usr/share/vala/vapi/gexiv2.vapi"
		]],
	}
	sh.run(checks[sub], { VER = version })
	-- No file of its own may be where @main/gexiv2, which is installed here,
	-- has one.
	sh.run([[
		test -e /usr/lib/libgexiv2-0.16.so.4
		both="$(cd "$ROOT" && find . \( -type f -o -type l \) | while read -r f; do
			if [ -e "/$f" ] || [ -L "/$f" ]; then echo "$f"; fi
		done)"
		if [ -n "$both" ]; then echo "also in @main/gexiv2: $both" >&2; exit 1; fi
	]])
	return true
end
