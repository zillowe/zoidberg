local version = ZOI.VERSION or "50.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball, which carries the vendored crates and their
-- Cargo source configuration (upstream's dist-vendor.sh), so the build
-- needs no network; the hash matches Fedora's sources file (sha512). GNOME
-- publishes no signature for it (Arch Linux builds the git tag, unsigned,
-- and fetches the crates).
local sha512 = "c02bdb4adc777f829a75b1c73ff964d6291209f303653a15b6c74177f9aaf5aa3cf06fe6c3bfc3f8b459279c9333fdc43a09f55892d0b3f87b6ac82bcffd6470"
local major = version:match("^(%d+)")

-- GNOME's welcome tour (shown on the first login), as Arch Linux builds
-- it: a GTK 4 and libadwaita program in Rust, with its desktop entry,
-- AppStream metadata and translations; Arch Linux's Cargo profile (LTO,
-- one codegen unit). Upstream's tests (desktop file, AppStream and schema
-- validation) run in test() as Arch Linux runs them.

metadata({
	name = "gnome-tour",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Guided tour and greeter for GNOME",
	long_description = [[
Tour introduces GNOME to those who use it for the first time. A few pages with pictures show how to open the overview, start and arrange applications, and move between workspaces.
]],
	website = "https://gitlab.gnome.org/GNOME/gnome-tour",
	git = "https://gitlab.gnome.org/GNOME/gnome-tour",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bilal Elmoussaoui and the GNOME Tour contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-tour",
	},
	bins = { "gnome-tour" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gnome-tour" },
		hints = { dnf = "gnome-tour", pacman = "gnome-tour", apt = "gnome-tour" },
	},
	tags = { "rust", "gnome", "gtk4", "welcome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-tour/" .. major .. "/gnome-tour-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-tour/" .. major .. "/gnome-tour-" .. version .. ".tar.xz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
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
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
		},
	},
})

local src = "gnome-tour-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		-- Arch Linux's Cargo profile; the vendored crates, offline.
		-- Cargo looks for the configuration that names them from where it
		-- runs (build) upwards, not beside Cargo.toml.
		sh.run([[
			ln -s "$SRC/.cargo" .cargo
			ln -s "$SRC/vendor" vendor
			export CARGO_NET_OFFLINE=true
			export CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
			meson compile -C build -j"$(nproc)"
		]], { SRC = src })
	end)
end

function package()
	sh.run([[CARGO_NET_OFFLINE=true meson install -C build --no-rebuild --destdir "$ROOT"]])
	zlicense(src .. "/LICENSE.md")
end

function test()
	-- Upstream's tests, as Arch Linux runs them, then the staged program.
	sh.run([[
		CARGO_NET_OFFLINE=true meson test -C build --print-errorlogs --no-rebuild
		test -x "$ROOT/usr/bin/gnome-tour"
		readelf -d "$ROOT/usr/bin/gnome-tour" | grep -q 'libadwaita-1'
		test -f "$ROOT/usr/share/applications/org.gnome.Tour.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Tour.metainfo.xml"
	]])
	return true
end
