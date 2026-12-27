local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned, and fetches the crates).
local sha512 =
	"49a1cf498f63227168599305c393f34e38f7f9a461262c1bdf08449d005cfca7c44d563fe7863e100a6da7152767cc066901c944f392ee6393778806f9e48f0b"
local series = version:match("^(%d+)")

-- Snapshot, GNOME's camera application, as Arch Linux builds it: Rust
-- (gtk-rs, gstreamer-rs and its own aperture camera library), camera access
-- through the portal and PipeWire, capture with GStreamer's camerabin, photos
-- saved and previewed with glycin, QR code detection, X11 support for GTK's
-- X11 backend, with Arch Linux's Cargo profile. The crates come from
-- Cargo.lock: prepare() fetches them (`cargo fetch --locked`, checked against
-- the lock file's hashes) into the build directory's cargo-home, where the
-- build's Cargo looks for them; the build itself runs offline. Upstream's
-- tests are run but their result is ignored, as Arch Linux does (some need a
-- camera or a display).

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/snapshot/" .. series .. "/snapshot-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/snapshot/" .. series .. "/snapshot-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "snapshot",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Take pictures and videos",
	website = "https://apps.gnome.org/Snapshot/",
	git = "https://gitlab.gnome.org/GNOME/snapshot",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Maximiliano Sandoval, Jamie Murphy and the Snapshot contributors",
		website = "https://gitlab.gnome.org/GNOME/snapshot",
	},
	bins = { "snapshot" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "snapshot", pacman = "snapshot", apt = "snapshot" },
	},
	tags = { "rust", "gtk", "camera", "desktop", "gnome" },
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/glycin:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gstreamer/gst-plugins-bad:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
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
			"zoi:@core/fontconfig",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/lcms2",
			"zoi:@core/libseccomp",
			"zoi:@main/glycin",
			"zoi:@main/glycin:gtk4",
			"zoi:@main/gstreamer/gst-plugin-gtk4",
			"zoi:@main/graphene",
			"zoi:@main/pango",
			"zoi:@main/pipewire:gst-plugin",
			"zoi:@main/gstreamer/gst-plugins-bad:libs",
			"zoi:@main/gstreamer/gst-plugins-base",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer/gst-plugins-good",
			"zoi:@main/gstreamer",
		},
	},
})

local src = "snapshot-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			export CARGO_HOME="$PWD/build/cargo-home"
			cargo fetch --locked --manifest-path "$SRC/Cargo.toml" --target "$(rustc -vV | sed -n 's/host: //p')"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dx11=enabled" })
		-- Arch Linux's Cargo profile; the fetched crates, offline.
		sh.run([[
			export CARGO_NET_OFFLINE=true
			export CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
			meson compile -C build -j"$(nproc)"
		]])
	end)
end

function package()
	sh.run([[CARGO_NET_OFFLINE=true meson install -C build --no-rebuild --destdir "$ROOT"]])
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[[
		CARGO_NET_OFFLINE=true meson test -C build --no-rebuild --print-errorlogs || true
		bin="$ROOT/usr/bin/snapshot"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libgstreamer-1.0'
		readelf -d "$bin" | grep -q 'libadwaita-1'
		test -f "$ROOT/usr/share/applications/org.gnome.Snapshot.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Snapshot.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
	]]
	)
	return true
end
