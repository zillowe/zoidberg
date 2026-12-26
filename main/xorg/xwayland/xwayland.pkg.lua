local version = ZOI.VERSION or "26.1.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Arch Linux's and Alpine Linux's sha512sums.
local sha512 =
	"fe3a3caedf82d2f7e7f7dc307ea7bb772021f3db5e3d42877839b24c36af4e566bbc79a6aa43c8ec4a01feb2ce29c469f9343beb969a9df4006e22aa3de538f8"
-- Upstream signs the release with 67DC86F2623FC5FD4BB5225D14706DBE1E4B4540
-- (Olivier Fourdan, listed by Arch Linux), but it is a DSA-1024 key, which
-- Zoi's verifier (Sequoia's standard policy) rejects; the pinned hash is the
-- trust anchor.

-- As Arch Linux's xorg-xwayland: the X server that runs X11 clients under a
-- Wayland compositor (KWin, Mutter), with glamor (GBM and EGL from Mesa),
-- DRI3, the SECURITY extension, libdecor window decorations for the rootful
-- mode, libei for emulated input through the portals, and IPv6; no Xvfb and
-- no XDMCP, as Arch. Parlex has no full X.Org server (Wayland sessions only),
-- so what Arch Linux takes from xorg-server-common stays here: the protocol
-- error table (/usr/lib/xorg/protocol.txt) and the Xserver manual page; its
-- dependencies (xkbcomp and the XKB data) are this package's.

metadata({
	name = "xwayland",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X server running X11 clients under Wayland",
	website = "https://wayland.freedesktop.org/xserver.html",
	git = "https://gitlab.freedesktop.org/xorg/xserver",
	-- As Arch Linux (its LicenseRef-Adobe-Display-PostScript, -DEC-3-Clause
	-- and -HPND-sell-MIT-disclaimer-xserver are the notices in COPYING).
	license = "BSD-3-Clause AND HPND AND HPND-sell-variant AND ICU AND ISC AND MIT AND MIT-open-group AND NTP AND SGI-B-2.0 AND SMLNJ AND X11 AND X11-distribute-modifications-variant",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "Xwayland" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "Xwayland" },
		hints = { dnf = "xorg-x11-server-Xwayland", pacman = "xorg-xwayland" },
	},
	tags = { "c", "x11", "xorg", "wayland", "display-server" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/archive/individual/xserver/xwayland-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/libdrm",
					"zoi:@core/libtirpc",
					"zoi:@core/meson",
					"zoi:@core/nettle",
					"zoi:@core/ninja",
					"zoi:@core/pixman",
					"zoi:@core/pixman:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/font-util",
					"zoi:@core/xorg/libxau:dev",
					"zoi:@core/xorg/libxkbfile:dev",
					"zoi:@core/xorg/libxshmfence:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/xorg/xtrans",
					"zoi:@main/libdecor",
					"zoi:@main/libei",
					"zoi:@main/libepoxy",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
					"zoi:@main/xorg/libxcvt",
					"zoi:@main/xorg/libxfont2:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/libtirpc",
			"zoi:@core/nettle",
			"zoi:@core/pixman",
			"zoi:@core/systemd:libs",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libxau",
			"zoi:@core/xorg/libxshmfence",
			"zoi:@main/libdecor",
			"zoi:@main/libei",
			"zoi:@main/libepoxy",
			"zoi:@main/libglvnd",
			"zoi:@main/mesa",
			"zoi:@main/xorg/libxcvt",
			"zoi:@main/xorg/libxfont2",
			-- what Arch Linux's xorg-server-common brings: the keymap
			-- compiler and the XKB data it reads
			"zoi:@core/xkeyboard-config",
			"zoi:@main/xorg/xkbcomp",
		},
	},
})

local src = "xwayland-" .. version

function build()
	meson.setup(src, "build", {
		"-Dipv6=true",
		"-Dxvfb=false",
		"-Dxdmcp=false",
		"-Dxcsecurity=true",
		"-Ddri3=true",
		"-Dglamor=true",
		"-Dlibdecor=true",
		"-Dxkb_dir=/usr/share/X11/xkb",
		"-Dxkb_output_dir=/var/lib/xkb",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests need Xvfb or a running compositor (Arch Linux runs
	-- none); the staged server reports its version and features, and links
	-- what the build options asked for.
	sh.run(
		[[
		x="$ROOT/usr/bin/Xwayland"
		"$x" -version 2>&1 | grep -q "Xwayland Version $VER"
		for l in libepoxy libdecor libei libxcvt libXfont2 libgbm; do
			readelf -d "$x" | grep -q "$l" || { echo "Xwayland does not link $l" >&2; exit 1; }
		done
		test -f "$ROOT/usr/lib/xorg/protocol.txt"
		ls "$ROOT"/usr/share/man/man1/Xwayland.1* "$ROOT"/usr/share/man/man1/Xserver.1* >/dev/null
		pkg-config --exists --print-errors --with-path="$ROOT/usr/share/pkgconfig" xwayland
	]],
		{ VER = version }
	)
	return true
end
