local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag signed by Maximiliano Sandoval, which
-- needs a checkout).
local sha512 =
	"ef99375f5d464ee0b4bf0c7385ffe54e88117338f64b9f0965077a9ed9ff6ef97173882c2822f9de314f255c5ae59a4e458791aef5b88645d9500d27026346b0"
local series = version:match("^(%d+)")
-- Arch Linux's patches (from upstream merge requests).
local patches = {
	"gnome-clocks-geolocation-lifecycle.patch",
	"gnome-clocks-geolocation-toggle.patch",
	"gnome-clocks-only-background-when-active.patch",
	"gnome-clocks-alarm-service.patch",
	"gnome-clocks-background-request.patch",
}

-- GNOME Clocks, as Arch Linux builds gnome-clocks: world clocks with
-- libgweather, GeoClue and geocode-glib, alarms, stopwatch and timers,
-- background running through the portal (libportal), the GNOME Shell search
-- provider and the user help, with Arch Linux's five patches (geolocation only
-- when needed and a toggle for it, alarms handled outside the window, the
-- background portal request, no background running when inactive).
-- (Arch Linux lists vorbis-tools as a build dependency; 51.0 does not use it.)

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gnome-clocks/" .. series .. "/gnome-clocks-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gnome-clocks/" .. series .. "/gnome-clocks-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "gnome-clocks",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Clocks applications for GNOME",
	website = "https://apps.gnome.org/Clocks/",
	git = "https://gitlab.gnome.org/GNOME/gnome-clocks",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Paolo Borelli, Allan Day and the GNOME Clocks contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-clocks",
	},
	bins = { "gnome-clocks" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-clocks", pacman = "gnome-clocks", apt = "gnome-clocks" },
	},
	tags = { "vala", "gtk", "clock", "alarm", "desktop", "gnome" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/ffmpeg",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/icu",
					"zoi:@core/itstool",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/geoclue:dev",
					"zoi:@main/geocode-glib:dev",
					"zoi:@main/gnome/gnome-desktop:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgweather-4:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/libportal:dev",
					"zoi:@main/libportal:gtk4",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@main/dconf",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/icu",
			"zoi:@main/geoclue",
			"zoi:@main/geocode-glib",
			"zoi:@main/gnome/gnome-desktop",
			"zoi:@main/gnome/libgweather-4",
			"zoi:@main/gsettings-desktop-schemas",
			"zoi:@main/libportal",
			"zoi:@main/libportal:gtk4",
		},
	},
})

local src = "gnome-clocks-" .. version

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
	end)
end

function build()
	once.run("built", function()
		-- FFmpeg encodes the alarm sounds, as vorbis-tools is not packaged:
		-- upstream calls oggenc IN --serial 0 -o OUT.
		sh.run([[
			cat > oggenc <<'EOF'
#!/bin/sh
exec ffmpeg -nostdin -v error -y -i "$1" -map 0:a -c:a libvorbis -q:a 3 \
	-fflags +bitexact -flags +bitexact -serial_offset 0 -f ogg "$5"
EOF
			chmod 755 oggenc
			printf "[binaries]\noggenc = '%s'\n" "$PWD/oggenc" > oggenc.ini
		]])
		meson.setup(src, "build", { "--native-file=oggenc.ini" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSE.md")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the desktop entry, AppStream
	-- and schema checks), then the staged files.
	meson.test("build")
	sh.run(
		[[
		sounds="$ROOT/usr/share/sounds/gnome/default/alarms"
		test "$(ls "$sounds" | wc -l)" = "$(ls "$SRC"/data/sounds/alarms/*.flac | grep -vc beep-beep)"
		test "$(ffprobe -v error -show_entries stream=codec_name -of csv=p=0 "$sounds/bird.oga")" = vorbis
		bin="$ROOT/usr/bin/gnome-clocks"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libgweather-4'
		readelf -d "$bin" | grep -q 'libgnome-desktop-4'
		test -f "$ROOT/usr/share/applications/org.gnome.clocks.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.clocks.metainfo.xml"
		test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.clocks.search-provider.ini"
		test -f "$ROOT/usr/share/help/C/gnome-clocks/index.page"
	]],
		{ SRC = src }
	)
	return true
end
