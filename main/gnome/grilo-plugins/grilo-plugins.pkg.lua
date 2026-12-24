local version = ZOI.VERSION or "0.3.18"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"cd741ab573871bfdede1d5debad65e925dd4ec936f0aa8f21d3963b9fff88bfba60ee17c7f46c05179624c4af2133b02783c8c71d5091a23de849d3d221f47e6"
local series = version:match("^(%d+%.%d+)")
-- Arch Linux's patches: the Tracker tests off (they need a running indexer)
-- and a fix for the Lua XML tests.
local patches = {
	"0001-HACK-Disable-Tracker-tests.patch",
	"0002-lua-xml-Fix-lua-tests.patch",
}

-- The plugins of Grilo, as Arch Linux builds grilo-plugins: local files,
-- metadata and media art, the Tracker 3 (TinySPARQL) index GNOME Music
-- browses, bookmarks and metadata store (gom, SQLite), podcasts, optical
-- media and playlists (totem-pl-parser), DMAP/DAAP shares (libdmapsharing),
-- Freebox (Avahi), Chromaprint fingerprints (GStreamer), dLeyna (DLNA, over
-- D-Bus), Flickr (liboauth), Magnatune, Shoutcast, TheTVDB, TMDb, Gravatar,
-- and the Lua source factory (Lua 5.4, with GNOME Online Accounts) with its
-- sources, plus the help. The Tracker 2 plugin is off, as in Arch Linux.
-- Upstream's build picks the first Lua it finds and tries plain `lua` first,
-- which is Lua 5.5 here; prepare() drops that name so it uses lua54.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/grilo-plugins/" .. series .. "/grilo-plugins-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/grilo-plugins/" .. series .. "/grilo-plugins-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "grilo-plugins",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Plugins for Grilo",
	website = "https://wiki.gnome.org/Projects/Grilo",
	git = "https://gitlab.gnome.org/GNOME/grilo-plugins",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Igalia and the Grilo contributors",
		website = "https://gitlab.gnome.org/GNOME/grilo-plugins",
	},
	bins = {},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "grilo-plugins", pacman = "grilo-plugins", apt = "grilo-plugins-0.3" },
	},
	tags = { "c", "plugins", "multimedia", "gnome" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gperf",
					"zoi:@core/itstool",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libarchive",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/sqlite",
					"zoi:@main/avahi:dev",
					"zoi:@main/gnome/gnome-online-accounts:dev",
					"zoi:@main/gnome/gom:dev",
					"zoi:@main/gnome/grilo:dev",
					"zoi:@main/gnome/libdmapsharing:dev",
					"zoi:@main/gnome/libmediaart:dev",
					"zoi:@main/gnome/librest:dev",
					"zoi:@main/gnome/tinysparql:dev",
					"zoi:@main/gnome/totem-pl-parser:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/liboauth:dev",
					"zoi:@main/lua54",
				},
			},
		},
	},
	test = {
		required = {
			-- dbus-run-session, the tests' session bus, and what the tests play
			-- (as Arch Linux's checkdepends).
			"zoi:@core/dbus",
			"zoi:@main/gnome/localsearch",
			-- The Chromaprint test needs its chromaprint element.
			"zoi:@main/gstreamer/gst-plugins-bad",
			"zoi:@main/gstreamer/gst-plugins-base",
			"zoi:@main/gstreamer/gst-plugins-good",
			"zoi:@main/python/pygobject",
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/json-glib",
			"zoi:@core/libarchive",
			"zoi:@core/libxml2",
			"zoi:@core/sqlite",
			"zoi:@main/avahi",
			"zoi:@main/chromaprint",
			"zoi:@main/gnome/gnome-online-accounts:libgoa",
			"zoi:@main/gnome/gom",
			"zoi:@main/gnome/grilo",
			"zoi:@main/gnome/libdmapsharing",
			"zoi:@main/gnome/libmediaart",
			"zoi:@main/gnome/librest",
			"zoi:@main/gnome/tinysparql",
			"zoi:@main/gnome/totem-pl-parser",
			"zoi:@main/gstreamer/gst-plugins-bad",
			"zoi:@main/gstreamer",
			"zoi:@main/liboauth",
			"zoi:@main/lua54",
		},
		optional = {
			"zoi:@main/gnome/localsearch: the Tracker 3 plugin's local index",
		},
	},
})

local src = "grilo-plugins-" .. version

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
		-- Lua 5.4 only (see above).
		sh.run([[sed -i "/^  'lua',\$/d" "$SRC/meson.build"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Denable-tracker=no",
			"-Denable-tracker3=yes",
			"-Denable-lua-factory=yes",
			"-Denable-dmap=yes",
			"-Dgoa=enabled",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(), on a session bus), then the
	-- staged plugins.
	sh.run(
		[[
		# The tracker3 test runs LocalSearch, which reads its schemas and
		# sorts files by MIME type; install hooks make both databases, and
		# hooks do not run here.
		glib-compile-schemas /usr/share/glib-2.0/schemas
		PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
		dbus-run-session -- meson test -C build --print-errorlogs
		d="$ROOT/usr/lib/grilo-0.3"
		for p in bookmarks chromaprint daap dleyna dpap filesystem flickr freebox gravatar localmetadata \
		    luafactory magnatune metadatastore opticalmedia podcasts shoutcast thetvdb tmdb tracker3; do
		    test -e "$d/libgrl$p.so"
		done
		readelf -d "$d/libgrlluafactory.so" | grep -q 'liblua5.4'
		readelf -d "$d/libgrldaap.so" | grep -q 'libdmapsharing-4.0'
		ls "$ROOT"/usr/share/grilo-plugins/grl-lua-factory/*.lua >/dev/null
	]]
	)
	return true
end
