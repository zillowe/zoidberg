local version = ZOI.VERSION or "51.2"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag signed by Sophie Herold, which needs a
-- checkout, and fetches the crates).
local sha512 =
	"99a565cf766b48086bca652e5813c4073910ce322483d86a7bee31118a6992389ade38b65708ab2bb65fec997d4239aa7e9458691f58678e162bc16a7c604525"
local series = version:match("^(%d+)")

-- Loupe, GNOME's image viewer, as Arch Linux builds it: Rust (gtk-rs),
-- images decoded in glycin's sandboxed loaders (bubblewrap and seccomp),
-- colour management with lcms2, image locations named with libgweather,
-- and the user help, with Arch Linux's Cargo profile. The crates come from
-- Cargo.lock: prepare() fetches them into the build directory's cargo-home,
-- where the build's Cargo looks for them; the build itself runs offline.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/loupe/" .. series .. "/loupe-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/loupe/" .. series .. "/loupe-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "loupe",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A simple image viewer for GNOME",
	website = "https://apps.gnome.org/Loupe/",
	git = "https://gitlab.gnome.org/GNOME/loupe",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sophie Herold and the Loupe contributors",
		website = "https://gitlab.gnome.org/GNOME/loupe",
	},
	bins = { "loupe" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "loupe", pacman = "loupe", apt = "loupe" },
	},
	tags = { "rust", "gtk", "image", "viewer", "desktop", "gnome" },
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
					"zoi:@core/itstool",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/glycin:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgweather-4:dev",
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
			"zoi:@core/bubblewrap",
			"zoi:@core/fontconfig",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/lcms2",
			"zoi:@core/libseccomp",
			"zoi:@main/cairo",
			"zoi:@main/glycin",
			"zoi:@main/glycin:gtk4",
			"zoi:@main/gnome/libgweather-4",
			"zoi:@main/graphene",
		},
	},
})

local src = "loupe-" .. version

function prepare()
	once.run("prepared", function()
		-- The crates of Cargo.lock (`cargo fetch --locked`, checked against the
		-- lock file's hashes) into the cargo-home the build's Cargo uses, as
		-- Arch Linux does; the build then runs offline.
		sh.run([[
			export CARGO_HOME="$PWD/build/cargo-home"
			cargo fetch --locked --manifest-path "$SRC/Cargo.toml" --target "$(rustc -vV | sed -n 's/host: //p')"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {

		})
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
	zlicense(src .. "/COPYING.md")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged files.
	sh.run(
		[[
		CARGO_NET_OFFLINE=true meson test -C build --no-rebuild --print-errorlogs
		bin="$ROOT/usr/bin/loupe"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libadwaita-1'
		test -f "$ROOT/usr/share/applications/org.gnome.Loupe.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Loupe.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/help/C/loupe/index.page"
	]]
	)
	return true
end
