local version = ZOI.VERSION or "1.3.3"
local sha512 = "3562d6a83af01ab9c12fb3e4710e3233078296c1275a69c6ac5ebe7461e95404d6504c4fde82f501f861b3ae960b7d13052bcb359a62dfc078ade29e08b86735"
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"
local files = REQUIRE("files")
local once = REQUIRE("once")

-- As Arch Linux: the terminal front-ends (tty, curses, emacs, and the
-- curses fallback), the GNOME 3 front-end (gcr-4) and the Qt 6 front-end,
-- with libsecret passphrase caching. Arch Linux ships them in one package;
-- here the graphical front-ends are sub-packages, so the console pinentry
-- does not pull in gcr or Qt:
--   main:   the pinentry wrapper and the tty, curses and emacs front-ends
--   gnome3: pinentry-gnome3 (gcr-4)
--   qt:     pinentry-qt (Qt 6) with its desktop entry and icon
-- The `pinentry` wrapper is Arch Linux's: on a graphical session it runs
-- the first installed front-end of gnome3, gtk, qt (qt first on KDE and
-- LXQt), then curses and tty.
-- Off: pinentry-gtk (Arch Linux builds the GTK 2 front-end against
-- gtk2-compat, a GTK 2 API shim over GTK 3 that Zoidberg does not have;
-- the gnome3 front-end covers GTK desktops). pinentry-qt uses KF6
-- GuiAddons and KF6 WindowSystem, as Arch Linux, for the Caps Lock warning
-- and window parenting on Wayland.

local gnome3_files = { "usr/bin/pinentry-gnome3" }
local qt_files = {
	"usr/bin/pinentry-qt",
	"usr/share/applications/org.gnupg.pinentry-qt.desktop",
	"usr/share/pixmaps/pinentry.png",
}

metadata({
	name = "pinentry",
	repo = "core",
	version = version,
	revision = "4",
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
	sub_packages = { "main", "gnome3", "qt" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"pinentry",
			"pinentry-curses",
			"pinentry-emacs",
			"pinentry-tty",
		},
		gnome3 = { "pinentry-gnome3" },
		qt = { "pinentry-qt" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "pinentry" },
			hints = { dnf = "pinentry", pacman = "pinentry" },
		},
		gnome3 = {
			commands = { "pinentry-gnome3" },
			hints = { dnf = "pinentry-gnome3", pacman = "pinentry" },
		},
		qt = {
			commands = { "pinentry-qt" },
			hints = { dnf = "pinentry-qt", pacman = "pinentry" },
		},
	},
	tags = { "c", "cli", "gnupg", "password", "gui" },
	sources = {
		{
			url = {
				"https://www.gnupg.org/ftp/gcrypt/pinentry/pinentry-" .. version .. ".tar.bz2",
				"https://gnupg.org/ftp/gcrypt/pinentry/pinentry-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/libassuan",
					"zoi:@core/libgpg-error",
					-- passphrase caching in the Secret Service
					"zoi:@core/libsecret",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					-- the gnome3 front-end
					"zoi:@main/gnome/gcr-4:dev",
					-- the qt front-end
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- The pinentry wrapper is a bash script that probes the
					-- front-ends with ldd (glibc).
					"zoi:@core/bash",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libassuan",
					"zoi:@core/libgpg-error",
					"zoi:@core/libsecret",
					"zoi:@core/ncurses",
				},
				optional = {
					"zoi:@core/pinentry:gnome3: the GNOME 3 front-end (gcr-4)",
					"zoi:@core/pinentry:qt: the Qt 6 front-end",
				},
			},
			gnome3 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libassuan",
					"zoi:@core/libgpg-error",
					"zoi:@core/libsecret",
					"zoi:@core/ncurses",
					"zoi:@core/pinentry",
					"zoi:@main/gnome/gcr-4",
				},
			},
			qt = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libassuan",
					"zoi:@core/libgpg-error",
					"zoi:@core/libsecret",
					"zoi:@core/ncurses",
					"zoi:@core/pinentry",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/qt6-base",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Options follow Arch Linux's PKGBUILD (with its CXXFLAGS=-std=c++17
	-- for the Qt front-end); the front-ends Arch Linux leaves to configure's
	-- defaults are disabled explicitly so a stray library cannot add one.
	once.run("built", function()
		cmd(
			[[
			cd "pinentry-$VER"
			CXXFLAGS="${CXXFLAGS:-} -std=c++17" ./configure \
				--prefix=/usr \
				--enable-pinentry-tty \
				--enable-pinentry-curses \
				--enable-fallback-curses \
				--enable-pinentry-emacs \
				--enable-pinentry-gnome3 \
				--enable-pinentry-qt \
				--disable-pinentry-gtk2 \
				--disable-pinentry-qt5 \
				--disable-pinentry-qt4 \
				--disable-pinentry-tqt \
				--disable-pinentry-efl \
				--disable-pinentry-fltk \
				--enable-libsecret
			make -j"$(nproc)"
		]],
			opts
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Arch Linux's `pinentry` wrapper picks a front-end from the session
	-- instead of the plain symlink upstream installs. Installed whole, then
	-- each sub-package keeps its files.
	cmd(
		[[
		cd "pinentry-$VER"
		make DESTDIR="$ROOT" install
		rm -f "$ROOT/usr/bin/pinentry"
		install -Dm755 "$PKGLUADIR/files/pinentry" "$ROOT/usr/bin/pinentry"
	]],
		opts
	)
	if sub == "main" then
		files.remove(gnome3_files)
		files.remove(qt_files)
	elseif sub == "gnome3" then
		files.keep(gnome3_files)
	elseif sub == "qt" then
		files.keep(qt_files)
	end

	zlicense("pinentry-" .. version .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- The front-ends speak the Assuan protocol on stdin and stdout, which
	-- needs no terminal or display (without one the graphical front-ends
	-- fall back to curses): each greets, reports its version, and closes.
	-- They link libsecret for passphrase caching.
	local checks = {
		main = [[
			for f in tty curses; do
				out="$(printf 'GETINFO version\nGETINFO flavor\nBYE\n' | "$ROOT/usr/bin/pinentry-$f")"
				printf '%s\n' "$out" | grep -qE '^OK Pleased to meet you(, process [0-9]+)?$'
				printf '%s\n' "$out" | grep -q "^D $VER"
				printf '%s\n' "$out" | grep -qx "D $f"
				readelf -d "$ROOT/usr/bin/pinentry-$f" | grep -qF '[libsecret-1.so.0]'
			done
			bash -n "$ROOT/usr/bin/pinentry"
			test ! -e "$ROOT/usr/bin/pinentry-gnome3"
			test ! -e "$ROOT/usr/bin/pinentry-qt"
		]],
		gnome3 = [[
			f="$ROOT/usr/bin/pinentry-gnome3"
			out="$(env -u DISPLAY -u WAYLAND_DISPLAY sh -c 'printf "GETINFO version\nBYE\n" | "$1"' sh "$f")"
			printf '%s\n' "$out" | grep -qE '^OK Pleased to meet you(, process [0-9]+)?$'
			printf '%s\n' "$out" | grep -q "^D $VER"
			readelf -d "$f" | grep -qF '[libgcr-4.so.4]'
			readelf -d "$f" | grep -qF '[libsecret-1.so.0]'
		]],
		qt = [[
			f="$ROOT/usr/bin/pinentry-qt"
			out="$(env -u DISPLAY -u WAYLAND_DISPLAY sh -c 'printf "GETINFO version\nBYE\n" | "$1"' sh "$f")"
			printf '%s\n' "$out" | grep -qE '^OK Pleased to meet you(, process [0-9]+)?$'
			printf '%s\n' "$out" | grep -q "^D $VER"
			readelf -d "$f" | grep -qF '[libQt6Widgets.so.6]'
			readelf -d "$f" | grep -qF '[libKF6GuiAddons.so.6]'
			readelf -d "$f" | grep -qF '[libKF6WindowSystem.so.6]'
			grep -q '^Exec=.*pinentry-qt' "$ROOT/usr/share/applications/org.gnupg.pinentry-qt.desktop"
			test -s "$ROOT/usr/share/pixmaps/pinentry.png"
		]],
	}
	if checks[sub] then
		cmd(checks[sub], opts)
	end
	return true
end
