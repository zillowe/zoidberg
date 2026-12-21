local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "4c54087f4742c14b94a80b50be32c3a891591f3ea1ae3ba8f4b677480a610beee9855ca7f000ed9869b8350bf54b61584799e371c35d706724fa3ea8f5406157"
local major = version:match("^(%d+)")

-- GNOME's keyboard layout viewer, as Arch Linux builds it: the GTK 4 and
-- libadwaita program GNOME Settings and GNOME Shell open to show an input
-- source's layout (xkbcommon keymaps, Wayland's keymap when running there),
-- with its pkg-config file (GNOME Settings checks for it). Upstream's tests
-- run in test() as Arch Linux runs them.

metadata({
	name = "tecla",
	repo = "main/gnome",
	version = version,
	revision = "1",
	description = "Keyboard layout viewer",
	website = "https://gitlab.gnome.org/GNOME/tecla",
	git = "https://gitlab.gnome.org/GNOME/tecla",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Carlos Garnacho and the Tecla contributors",
		website = "https://gitlab.gnome.org/GNOME/tecla",
	},
	bins = { "tecla" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "tecla" },
		hints = { dnf = "tecla", pacman = "tecla", apt = "tecla" },
	},
	tags = { "c", "gnome", "keyboard", "gtk4" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/tecla/" .. major .. "/tecla-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/tecla/" .. major .. "/tecla-" .. version .. ".tar.xz",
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
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libxkbcommon",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/libxkbcommon",
			"zoi:@core/wayland",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/pango",
		},
	},
})

local src = "tecla-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (desktop file and metadata validation), as Arch
	-- Linux runs them, then the staged program and its pkg-config file.
	sh.run([[
		meson test -C build --print-errorlogs
		test -x "$ROOT/usr/bin/tecla"
		readelf -d "$ROOT/usr/bin/tecla" | grep -q 'libxkbcommon'
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --with-path="$ROOT/usr/lib/pkgconfig" --modversion tecla)" = "$VER"
		test -f "$ROOT/usr/share/applications/org.gnome.Tecla.desktop"
	]], { VER = version })
	return true
end
