local version = ZOI.VERSION or "2.15.0"
-- The hash matches Gentoo's Manifest, whose BLAKE2B matches Arch Linux's
-- PKGBUILD.
local sha512 = "5c29e8ee1e5c83b10c51251fa171899ee6e65ff7638e58d774eae05e348c42df8363a7bb9de1894f96a66975bde361310edf418a33423aabba377d0a37a48b8e"
-- Release signing key (Werner Lemberg), FreeType's maintainer; listed as a
-- valid key by Arch Linux.
local signing_key = "E30674707856409FF1948010BE6C3AAC63AD8E3F"

metadata({
	name = "freetype2",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Font rasterization library",
	website = "https://www.freetype.org/",
	git = "https://gitlab.freedesktop.org/freetype/freetype",
	license = "FTL OR GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The FreeType Project",
		website = "https://www.freetype.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libfreetype.so.6" },
		hints = { dnf = "freetype", pacman = "freetype2" },
	},
	provides = { "libfreetype.so" },
	backup = { "${usrroot}/etc/profile.d/freetype2.sh" },
	tags = { "c", "library", "font" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/brotli",
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/brotli",
			"zoi:@core/bzip2",
			"zoi:@core/glibc",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "freetype-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://download-mirror.savannah.gnu.org/releases/freetype" \
				"https://download.savannah.gnu.org/releases/freetype"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "freetype-$VER.tar.xz"
		fetch "freetype-$VER.tar.xz.sig"
		echo "$SHA512  freetype-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- Arch Linux's patches: the table validation modules, subpixel
	-- rendering, and long PCF family names.
	cmd(
		[[
		tar -xf "freetype-$VER.tar.xz"
		cd "freetype-$VER"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
	]],
		opts
	)
end

function build()
	-- As Arch Linux's library, except that Arch builds it with the ft2demos
	-- (X11/Qt programs) and with harfbuzz and libpng. Without them, there is
	-- no OpenType-aware autohinting of complex scripts and no PNG glyphs
	-- (colour emoji fonts); text rendering, as grub-mkfont uses, is not
	-- affected.
	cmd(
		[[
		meson setup \
			--prefix /usr \
			--libexecdir lib \
			--sbindir bin \
			--buildtype plain \
			--wrap-mode nodownload \
			-D b_pie=true \
			-D default_library=shared \
			-D error_strings=true \
			-D brotli=enabled \
			-D bzip2=enabled \
			-D zlib=system \
			-D harfbuzz=disabled \
			-D png=disabled \
			-D hvf=disabled \
			-D tests=disabled \
			"freetype-$VER" build
		meson compile -C build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		meson install -C build --destdir "$ROOT"
		install -D -m644 "$PKGLUADIR/files/freetype2.sh" "$ROOT/etc/profile.d/freetype2.sh"
	]],
		opts
	)
	local src = "freetype-" .. version
	zlicense(src .. "/LICENSE.TXT")
	zlicense(src .. "/docs/FTL.TXT")
	zlicense(src .. "/docs/GPLv2.TXT")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libfreetype.so"
		test -f "$ROOT/usr/include/freetype2/ft2build.h"
		test -f "$ROOT/usr/lib/pkgconfig/freetype2.pc"
	]],
		opts
	)
	return true
end
