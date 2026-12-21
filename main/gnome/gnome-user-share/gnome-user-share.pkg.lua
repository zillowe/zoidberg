local version = ZOI.VERSION or "48.3"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned). Its Rust crates are not vendored: prepare() fetches them
-- from the locked Cargo.lock, as Arch Linux does.
local sha512 = "21fcac0d49d1a1ec0d30c68e3cc0ba6bc88cefef7114adacaf65cf4fb3b52c89e4f71ea2d7a7685b44bd7a0573f56e44c0a4516389245969f472f71097a6bf00"
local major = version:match("^(%d+)")

-- GNOME's personal file sharing (Settings → Sharing → File Sharing), as Arch
-- Linux builds it: gnome-user-share-webdav, a Rust program that runs a
-- per-user Apache httpd serving the Public folder over WebDAV (mod_dav,
-- password protection through mod_auth_digest) and announces it over
-- DNS-SD (mod_dnssd), started by its systemd user unit, with its settings
-- schema and translations. With Arch Linux's patch building the program in
-- Cargo's release mode for every non-debug build type (patches/0001) and
-- Arch's Cargo profile. Upstream's tests run in test() as Arch Linux runs
-- them.

metadata({
	name = "gnome-user-share",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Easy to use user-level file sharing for GNOME",
	website = "https://gitlab.gnome.org/GNOME/gnome-user-share",
	git = "https://gitlab.gnome.org/GNOME/gnome-user-share",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gnome-user-share",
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
		hints = { dnf = "gnome-user-share", pacman = "gnome-user-share", apt = "gnome-user-share" },
	},
	tags = { "rust", "gnome", "file-sharing", "webdav" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-user-share/"
					.. major
					.. "/gnome-user-share-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-user-share/"
					.. major
					.. "/gnome-user-share-"
					.. version
					.. ".tar.xz",
			},
			sha512 = sha512,
		},
		{ path = "patches/0001-build-Use-cargo-release-for-all-buildtypes-except-de.patch" },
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/systemd",
					-- meson checks the httpd version.
					"zoi:@main/apache",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@main/apache",
			"zoi:@main/dconf",
			"zoi:@main/mod_dnssd",
		},
	},
})

local src = "gnome-user-share-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i ../0001-build-Use-cargo-release-for-all-buildtypes-except-de.patch
			# The crates, fetched into the build directory (CARGO_HOME), so
			# the offline build below finds them.
			export CARGO_HOME="$PWD/cargo-home"
			cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')" \
				--manifest-path "$SRC/Cargo.toml"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dhttpd=/usr/bin/httpd",
			"-Dmodules_path=/usr/lib/httpd/modules",
		})
		-- Arch Linux's Cargo profile; the fetched crates, offline.
		sh.run([[
			export CARGO_HOME="$PWD/cargo-home" CARGO_NET_OFFLINE=true
			export CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
			meson compile -C build -j"$(nproc)"
		]])
	end)
end

function package()
	sh.run([[CARGO_HOME="$PWD/cargo-home" CARGO_NET_OFFLINE=true meson install -C build --no-rebuild --destdir "$ROOT"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them, then the staged program,
	-- its httpd configuration and user unit.
	sh.run([[
		CARGO_HOME="$PWD/cargo-home" CARGO_NET_OFFLINE=true meson test -C build --print-errorlogs --no-rebuild
		test -x "$ROOT/usr/lib/gnome-user-share-webdav"
		ls "$ROOT"/usr/share/gnome-user-share/dav_user_*.conf >/dev/null
		test -f "$ROOT/usr/lib/systemd/user/gnome-user-share-webdav.service"
		test -f "$ROOT/usr/share/glib-2.0/schemas/org.gnome.desktop.file-sharing.gschema.xml"
	]])
	return true
end
