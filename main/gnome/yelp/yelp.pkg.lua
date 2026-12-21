local version = ZOI.VERSION or "49.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "8cca0fbc0b8bdf8d1881c408ef1b4d4f008fc05631b7a50b97288fdb11d1e06fe8ffc268354a23e6f59b76dd3d390759e25e5aa93cac6a487d09c2eb7665564c"
local major = version:match("^(%d+)")

-- GNOME's help browser, as Arch Linux builds it: Yelp (GTK 4, libadwaita
-- and WebKitGTK 6.0) showing Mallard and DocBook help through yelp-xsl,
-- manual pages (man-db, optional) and info pages, with xz and bzip2
-- compressed documents, its search index (SQLite), libyelp with its WebKit
-- web process extension, and Arch Linux's fix for DocBook links with
-- fragments (patches/0001, upstream's commit). Upstream's tests run in
-- test() as Arch Linux runs them.
--   main: Yelp, libyelp, its web extension, data and translations
--   dev:  libyelp's headers, .so link and pkg-config file (Arch keeps them
--         in yelp)

metadata({
	name = "yelp",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Get help with GNOME",
	website = "https://apps.gnome.org/Yelp/",
	git = "https://gitlab.gnome.org/GNOME/yelp",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shaun McCance and the Yelp contributors",
		website = "https://gitlab.gnome.org/GNOME/yelp",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "yelp", "gnome-help" },
		dev = {},
	},
	sub_provides = {
		main = { "libyelp-1.so" },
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
			commands = { "yelp", "gnome-help" },
			hints = { dnf = "yelp", pacman = "yelp", apt = "yelp" },
		},
	},
	tags = { "c", "gnome", "help", "documentation", "gtk4" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/yelp/" .. major .. "/yelp-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/yelp/" .. major .. "/yelp-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
		{ path = "patches/0001-yelp-fix-docbook-open.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/itstool",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/sqlite",
					"zoi:@core/xz",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/webkitgtk:dev",
					"zoi:@main/gnome/yelp-xsl",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/sqlite",
					"zoi:@core/xz",
					"zoi:@main/dconf",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/gnome/webkitgtk",
					"zoi:@main/gnome/yelp-xsl",
				},
				optional = {
					-- Manual pages.
					"zoi:@core/man-db",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/yelp",
				},
			},
		},
	},
})

local src = "yelp-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libyelp-1.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i ../0001-yelp-fix-docbook-open.patch]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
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
		-- Upstream's tests, as Arch Linux runs them, then the staged
		-- browser, its library and web extension.
		main = [[
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/yelp"
			test -e "$ROOT/usr/lib/libyelp-1.so.0"
			ls "$ROOT"/usr/lib/yelp-1/web-process-extensions/*.so >/dev/null
			readelf -d "$ROOT/usr/lib/libyelp-1.so.0" | grep -q 'libwebkitgtk-6.0'
			ls "$ROOT"/usr/share/applications/*.desktop | grep -qi yelp
		]],
		dev = [[
			ls "$ROOT"/usr/include/libyelp-1/*.h >/dev/null
			test -L "$ROOT/usr/lib/libyelp-1.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
