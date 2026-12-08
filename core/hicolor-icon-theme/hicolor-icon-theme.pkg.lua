local version = ZOI.VERSION or "0.18"
local sha512 = "07db44fb6bec797445740832fa2b3ba56f5f335834161a26a4e5f767a8c45c0885ef1189e887b56752bd20c4b1aac101c5d4a395df4177cd3817ee5105db0d37"
-- Release signing key (Matthias Klumpp), the one Arch Linux lists (Arch
-- builds the signed git tag; this is the signed release tarball).
local signing_key = "D33A3F0CA16B0ACC51A60738494C8A5FBF4DECEB"

metadata({
	name = "hicolor-icon-theme",
	repo = "core",
	version = version,
	revision = "1",
	description = "Freedesktop.org Hicolor icon theme",
	website = "https://gitlab.freedesktop.org/xdg/default-icon-theme",
	git = "https://gitlab.freedesktop.org/xdg/default-icon-theme",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "freedesktop.org",
		website = "https://www.freedesktop.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- Only the icon theme's directories: a host without it loses nothing a
	-- program needs to run, so every host counts as providing it.
	compat = {
		hints = { dnf = "hicolor-icon-theme", pacman = "hicolor-icon-theme" },
	},
	tags = { "data", "icons", "theme" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/meson",
					"zoi:@core/ninja",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "hicolor-icon-theme-" .. version .. ".tar.xz"
	cmd(
		[[
		base="https://icon-theme.freedesktop.org/releases"
		curl -sSfL --retry 3 --retry-all-errors "$base/hicolor-icon-theme-$VER.tar.xz" \
			-o "hicolor-icon-theme-$VER.tar.xz"
		curl -sSfL --retry 3 --retry-all-errors "$base/hicolor-icon-theme-$VER.tar.xz.asc" \
			-o "hicolor-icon-theme-$VER.tar.xz.asc"
		echo "$SHA512  hicolor-icon-theme-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "hicolor-icon-theme-$VER.tar.xz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (arch-meson defaults).
	cmd(
		[[
		meson setup "hicolor-icon-theme-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--auto-features=enabled \
			--wrap-mode=nodownload \
			-Db_pie=true
		meson compile -C build
	]],
		opts
	)
end

function package()
	-- Installs index.theme and the empty size/context directories other
	-- packages install their icons into.
	cmd(
		[[
		meson install -C build --destdir "$ROOT"
	]],
		opts
	)

	zlicense("hicolor-icon-theme-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		grep -q '^\[Icon Theme\]' "$ROOT/usr/share/icons/hicolor/index.theme"
		test -d "$ROOT/usr/share/icons/hicolor/48x48/apps"
		test -d "$ROOT/usr/share/icons/hicolor/scalable/apps"
	]],
		opts
	)
	return true
end
