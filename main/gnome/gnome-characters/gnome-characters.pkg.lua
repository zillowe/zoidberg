local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"c3d4f4c627f9902db55b57907be75eda9088fe200d401c2f8f175a41aca1c0fd05f37ec282b046f5f1f472a11cbb1188bdd4d1e614be5129affc52b707d16d93"
local series = version:match("^(%d+)")

-- GNOME Characters, as Arch Linux builds gnome-characters: a GJS
-- application with its small C helper library (libgc, Unicode data, PangoFT2
-- font coverage), the GNOME Shell search provider, and gnome-desktop's
-- script and language data. Upstream's tests run in a headless Weston, as
-- Arch Linux's check(); test() also checks the staged files.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gnome-characters/" .. series .. "/gnome-characters-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gnome-characters/" .. series .. "/gnome-characters-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "gnome-characters",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A character map application",
	website = "https://apps.gnome.org/Characters/",
	git = "https://gitlab.gnome.org/GNOME/gnome-characters",
	license = "BSD-3-Clause AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daiki Ueno and the GNOME Characters contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-characters",
	},
	bins = { "gnome-characters" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-characters", pacman = "gnome-characters", apt = "gnome-characters" },
	},
	tags = { "javascript", "gjs", "gtk", "unicode", "desktop", "gnome" },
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
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gperf",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gnome/gjs",
					"zoi:@main/gnome/gjs:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/pango:dev",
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
			"zoi:@main/fonts/noto-fonts-emoji",
			"zoi:@main/gnome/gjs",
			"zoi:@main/gnome/gnome-desktop",
			"zoi:@main/pango",
		},
	},
	test = {
		required = {
			-- upstream's tests' compositor (Arch Linux's checkdepends)
			"zoi:@main/weston",
		},
	},
})

local src = "gnome-characters-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dpangoft2=true", "-Dinstalled_tests=false" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYINGv2")
end

function test()
	-- Upstream's tests, as Arch Linux's check().
	sh.run([[
		export XDG_RUNTIME_DIR="$PWD/runtime-dir"
		mkdir -p -m 700 "$XDG_RUNTIME_DIR"
		export WAYLAND_DISPLAY="wl-zoi-$$"
		weston --backend=headless --socket="$WAYLAND_DISPLAY" --idle-time=0 &
		weston_pid=$!
		trap 'kill "$weston_pid"; wait' EXIT
		for i in $(seq 50); do test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" && break; sleep 0.2; done
		meson test -C build --print-errorlogs
	]])
	sh.run(
		[[
		# A link to its absolute path, not there yet.
		test -L "$ROOT/usr/bin/gnome-characters"
		test -f "$ROOT/usr/share/org.gnome.Characters/org.gnome.Characters"
		lib=$(ls "$ROOT"/usr/lib/org.gnome.Characters/libgc.so* | head -1)
		readelf -d "$lib" | grep -q 'libpangoft2'
		test -s "$ROOT/usr/lib/org.gnome.Characters/girepository-1.0/Gc-1.0.typelib"
		test -f "$ROOT/usr/share/applications/org.gnome.Characters.desktop"
		test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.Characters.search-provider.ini"
	]]
	)
	return true
end
