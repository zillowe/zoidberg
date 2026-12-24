local version = ZOI.VERSION or "16.0.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- The release tarball; the hash matches Alpine Linux's APKBUILD (sha512;
-- Arch Linux is still on 15.0.1). The release is also checked against its
-- signature, made with a key Arch Linux lists.
local sha512 =
	"23b7a1138833f8aacc57758231d14c2f1bc9ec20ad2fef125ffffb8d63853968e8a8ed2d8bbf6ad1600d7f40358a705ca24838a683e01b1c84279cf8ae1cfe48"
-- Marius Vlad, who signed 16.0.0 (listed by Arch Linux; key from
-- keys.openpgp.org).
local signing_key = "7032877A3EB1EAE3E4DC9DFBF63412E60947D6EF"

-- As Arch Linux builds it: Weston with every backend but VNC (DRM through
-- libseat/seatd or logind, headless, Wayland, X11, RDP through FreeRDP and
-- PipeWire), the GL and Vulkan renderers, Xwayland support, the desktop,
-- kiosk, IVI and Lua shells, LittleCMS colour management, JPEG and WebP
-- images, the demo and simple clients and the systemd notifier, with the
-- helpers in /usr/lib/weston. Left off: the VNC backend (it needs neatvnc
-- and aml, not packaged). Test suites of GTK 4, libadwaita, Nautilus and
-- other GNOME programs run under its headless backend; upstream's own
-- tests run on it too.

metadata({
	name = "weston",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Reference implementation of a Wayland compositor",
	website = "https://wayland.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/wayland/weston",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kristian Høgsberg and the Weston contributors",
		website = "https://wayland.freedesktop.org/",
	},
	bins = {
		"weston",
		"weston-debug",
		"weston-screenshooter",
		"weston-terminal",
		"wcap-decode",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "weston" },
		hints = { dnf = "weston", pacman = "weston", apt = "weston" },
	},
	tags = { "c", "wayland", "compositor", "display-server" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/wayland/weston/-/releases/"
				.. version
				.. "/downloads/weston-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/glslang",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libdrm",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libunwind",
					"zoi:@core/libva",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxkbcommon",
					"zoi:@core/lua",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pam",
					"zoi:@core/pixman:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/xcb-util-cursor:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/colord:dev",
					"zoi:@main/freerdp:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libdisplay-info",
					"zoi:@main/libevdev",
					"zoi:@main/libglvnd",
					"zoi:@main/libinput",
					"zoi:@main/mesa",
					"zoi:@main/mtdev",
					"zoi:@main/pango:dev",
					"zoi:@main/pipewire:dev",
					"zoi:@main/seatd",
					"zoi:@main/xorg/xwayland",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/fontconfig",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/lcms2",
			"zoi:@core/libdrm",
			"zoi:@core/libjpeg-turbo",
			"zoi:@core/libpng",
			"zoi:@core/libunwind",
			"zoi:@core/libva",
			"zoi:@core/libwebp",
			"zoi:@core/libxkbcommon",
			"zoi:@core/pam",
			"zoi:@core/pixman",
			"zoi:@core/systemd:libs",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/libxcursor",
			"zoi:@main/cairo",
			"zoi:@main/colord",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer",
			"zoi:@main/libdisplay-info",
			"zoi:@main/libevdev",
			"zoi:@main/libglvnd",
			"zoi:@main/libinput",
			"zoi:@main/mesa",
			"zoi:@main/mtdev",
			"zoi:@main/pango",
			"zoi:@main/seatd",
		},
		optional = {
			"zoi:@main/xorg/xwayland: the X11 clients of the Xwayland module",
			"zoi:@main/pipewire:libs: the PipeWire backend",
			"zoi:@main/freerdp: the RDP backend",
			"zoi:@core/vulkan-icd-loader: the Vulkan renderer",
			"zoi:@core/lua: the Lua shell",
		},
	},
	test = {
		required = {
			-- lavapipe, for the Vulkan renderer's tests.
			"zoi:@main/mesa:vulkan-swrast",
		},
	},
})

local src = "weston-" .. version

function build()
	meson.setup(src, "build", {
		"--libexecdir=lib/weston",
		"-Db_lto=false",
		"-Dbackend-vnc=false",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, on the headless backend (they need a runtime
	-- directory); then the staged compositor starts headless and listens on
	-- its socket.
	sh.run(
		[[
		export XDG_RUNTIME_DIR="$(mktemp -d)"
		chmod 700 "$XDG_RUNTIME_DIR"
		# The X server's sockets, for the Xwayland test.
		mkdir -p -m 1777 /tmp/.X11-unix
		meson test -C build --print-errorlogs
		# Weston looks for its library and modules where it gets installed.
		export LD_LIBRARY_PATH="$ROOT/usr/lib/weston:$ROOT/usr/lib"
		export WESTON_MODULE_MAP="headless-backend.so=$ROOT/usr/lib/libweston-16/headless-backend.so;kiosk-shell.so=$ROOT/usr/lib/weston/kiosk-shell.so"
		"$ROOT/usr/bin/weston" --version | grep -q "$VER"
		for b in drm headless wayland x11 rdp pipewire; do
			test -f "$ROOT/usr/lib/libweston-16/$b-backend.so"
		done
		test ! -e "$ROOT/usr/lib/libweston-16/vnc-backend.so"
		readelf -d "$ROOT/usr/lib/libweston-16/drm-backend.so" | grep -q libseat
		"$ROOT/usr/bin/weston" --backend=headless --socket=zoi-probe \
				--shell=kiosk-shell.so --idle-time=0 &
		pid=$!
		for i in $(seq 50); do test -S "$XDG_RUNTIME_DIR/zoi-probe" && break; sleep 0.2; done
		test -S "$XDG_RUNTIME_DIR/zoi-probe"
		kill -0 "$pid"
		kill "$pid"
		rm -r "$XDG_RUNTIME_DIR"
	]],
		{ VER = version }
	)
	return true
end
