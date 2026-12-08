local version = ZOI.VERSION or "1.3.3"
local sha512 = "3562d6a83af01ab9c12fb3e4710e3233078296c1275a69c6ac5ebe7461e95404d6504c4fde82f501f861b3ae960b7d13052bcb359a62dfc078ade29e08b86735"
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"

metadata({
	name = "pinentry",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Collection of simple PIN or passphrase entry dialogs which utilize the Assuan protocol",
	website = "https://gnupg.org/related_software/pinentry/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GnuPG Project",
		website = "https://www.gnupg.org",
	},
	bins = {
		"pinentry",
		"pinentry-curses",
		"pinentry-emacs",
		"pinentry-tty",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pinentry" },
		hints = { dnf = "pinentry", pacman = "pinentry" },
	},
	tags = { "c", "cli", "gnupg", "password" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libassuan",
					"zoi:@core/libgpg-error",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			-- The pinentry wrapper is a bash script that probes the
			-- front-ends with ldd (glibc).
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/libassuan",
			"zoi:@core/libgpg-error",
			"zoi:@core/ncurses",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "pinentry-" .. version .. ".tar.bz2"
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.gnupg.org/ftp/gcrypt/pinentry" \
				"https://gnupg.org/ftp/gcrypt/pinentry"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "pinentry-$VER.tar.bz2"
		fetch "pinentry-$VER.tar.bz2.sig"
		echo "$SHA512  pinentry-$VER.tar.bz2" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "pinentry-$VER.tar.bz2"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD for the terminal front-ends
	-- (tty, curses, emacs, and the curses fallback). Arch also builds the
	-- GNOME 3 (gcr), Qt 6 and GTK front-ends and libsecret caching; Zoidberg
	-- has none of glib2, libsecret, gcr, GTK or Qt, so those are disabled
	-- explicitly (Arch's CXXFLAGS=-std=c++17 only matters for the Qt
	-- front-end, so it is dropped too). The wrapper skips the missing
	-- front-ends.
	cmd(
		[[
		cd "pinentry-$VER"
		./configure \
			--prefix=/usr \
			--enable-pinentry-tty \
			--enable-pinentry-curses \
			--enable-fallback-curses \
			--enable-pinentry-emacs \
			--disable-pinentry-gnome3 \
			--disable-pinentry-gtk2 \
			--disable-pinentry-qt \
			--disable-pinentry-qt5 \
			--disable-pinentry-qt4 \
			--disable-pinentry-tqt \
			--disable-pinentry-efl \
			--disable-pinentry-fltk \
			--disable-libsecret
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- Arch Linux's `pinentry` wrapper picks a front-end from the session
	-- (here curses, then tty) instead of the plain symlink upstream installs.
	cmd(
		[[
		cd "pinentry-$VER"
		make DESTDIR="$ROOT" install
		rm -f "$ROOT/usr/bin/pinentry"
		install -Dm755 "$PKGLUADIR/files/pinentry" "$ROOT/usr/bin/pinentry"
	]],
		opts
	)

	zlicense("pinentry-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/pinentry-tty" --version]], opts)
	cmd([["$ROOT/usr/bin/pinentry-curses" --version]], opts)
	return true
end
