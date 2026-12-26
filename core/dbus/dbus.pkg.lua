local version = ZOI.VERSION or "1.16.6"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
local sha512 =
	"9cba4fa22f58736e2c783b1a7b67f0515ebc2d63fab10ce11a324d5843553a9e6a19022de91e4714754377abb12be7d2c101e35a1564f964fa0e23f51e18e48c"
-- Release signing key (Simon McVittie), matching Arch Linux's validpgpkeys.
-- Releases are signed by its subkey 7A073AD1AE694FA25BFF62E5235C099D3EB33076.
local signing_key = "DA98F25C0871C49A59EAFF2C4DE8FF2A63C7CC90"
-- libdbus-1.so.3 names its private symbols' version after the release
-- (LIBDBUS_PRIVATE_<version>). Only dbus's own programs use them, yet every
-- update trips CI's ABI check: put [abi-break] in the update's commit message;
-- nothing needs a rebuild.

-- As Arch Linux builds it: Arch's options and patches (patches/), the
-- manual pages but not the API documentation (Arch's dbus-docs), and
-- upstream's test suite with its GLib-based modular tests, as Arch runs it
-- (GLib builds with dbus for its own tests, as on Arch: both are already
-- in the registry). Rocky Linux's patches are for 1.14 (its CVE fix is in
-- 1.16.6). Rocky splits libs, daemon, tools and devel; this is one package
-- as Arch's, except for dbus-launch.
--
-- Beyond Arch (as Debian builds it): AppArmor mediation in dbus-daemon
-- (libapparmor) and X11 autolaunch in dbus-launch (libX11). dbus-launch is
-- the only program linking libX11, so it is its own sub-package, x11, as
-- Debian's dbus-x11: systems without X (servers, containers, Wayland-only
-- desktops) get no X libraries with dbus. Nothing in the X11 libraries
-- depends on dbus, so there is no cycle.

metadata({
	name = "dbus",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Freedesktop.org message bus system",
	website = "https://www.freedesktop.org/wiki/Software/dbus/",
	license = "AFL-2.1 OR GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The D-Bus developers",
		website = "https://gitlab.freedesktop.org/dbus/dbus",
	},
	-- main: the daemon, libdbus-1, the tools, headers and manual pages
	-- x11: dbus-launch, which can start a session bus for an X display
	sub_packages = { "main", "x11" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"dbus-cleanup-sockets",
			"dbus-daemon",
			"dbus-monitor",
			"dbus-run-session",
			"dbus-send",
			"dbus-test-tool",
			"dbus-update-activation-environment",
			"dbus-uuidgen",
		},
		x11 = { "dbus-launch" },
	},
	sub_provides = {
		main = { "libdbus" },
		x11 = {},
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
			libs = { "libdbus-1.so.3" },
			hints = { dnf = "dbus-libs", pacman = "dbus" },
		},
	},
	tags = { "c", "daemon", "library", "dbus", "ipc" },
	sources = {
		{
			url = "https://dbus.freedesktop.org/releases/dbus/dbus-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/apparmor:dev",
					"zoi:@core/audit:dev",
					"zoi:@core/docbook/xsl",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					-- the modular tests
					"zoi:@core/glib2",
					"zoi:@core/libcap-ng",
					"zoi:@core/libselinux",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/tar",
					"zoi:@core/xmlto",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/apparmor:libs",
					"zoi:@core/audit:libs",
					"zoi:@core/expat",
					"zoi:@core/glibc",
					"zoi:@core/libcap-ng",
					"zoi:@core/libselinux",
					"zoi:@core/systemd:libs",
				},
				optional = {
					"zoi:@core/dbus:x11: dbus-launch, a session bus for an X display",
				},
			},
			x11 = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/glibc",
					"zoi:@core/libselinux",
					"zoi:@core/xorg/libx11",
				},
			},
		},
	},
})

local opts = { check = true, env = { VER = version } }

local src = "dbus-" .. version

function prepare()
	-- 0001: upstream commit 2cb5882d (lock the dbus system account), as Arch.
	-- 0002: Arch's tweaks (no legacy config, no packaged runstatedir, the
	--       message bus user gets the fixed UID 81).
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/0001-systemd-create-locked-dbus-user-if-possible.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0002-Arch-Linux-tweaks.patch"
	]],
		{ SRC = src }
	)
end

function build()
	-- Arch Linux's options, plus AppArmor and X11 autolaunch (see the top).
	-- The API documentation (doxygen, ducktype, Qt help) is Arch's separate
	-- dbus-docs package and is not built; the manual pages are.
	meson.setup(src, "build", {
		"-Dapparmor=enabled",
		"-Ddbus_user=dbus",
		"-Dkqueue=disabled",
		"-Dlaunchd=disabled",
		"-Drelocation=disabled",
		"-Dselinux=enabled",
		"-Dx11_autolaunch=enabled",
		"-Dlibaudit=enabled",
		"-Dsystemd=enabled",
		"-Dxml_docs=enabled",
		"-Ddoxygen_docs=disabled",
		"-Dducktype_docs=disabled",
		"-Dqt_help=disabled",
		-- Valgrind's client headers (Arch's default finds none either).
		"-Dvalgrind=disabled",
		"-Dmodular_tests=enabled",
		"-Dinstalled_tests=false",
	})
	meson.compile("build")
end

function package(args)
	local sub = (args and args.sub) or "main"
	-- dbus-broker (provides "dbus-units") owns dbus.service, as Arch's
	-- dbus-broker-units; dbus keeps dbus.socket, the daemon, the library and
	-- the tools. The dbus system user comes from usr/lib/sysusers.d/dbus.conf
	-- (created by systemd's sysusers hook). Installed whole, then x11 keeps
	-- dbus-launch and its manual page, and main everything else.
	meson.install("build")
	sh.run([[
		rm -f "$ROOT"/usr/lib/systemd/system/dbus.service "$ROOT"/usr/lib/systemd/user/dbus.service
		rm -rf "$ROOT"/usr/share/doc/dbus
	]])
	local launch = { "usr/bin/dbus-launch", "usr/share/man/man1/dbus-launch.1*" }
	if sub == "x11" then
		files.keep(launch)
		zlicense(src .. "/COPYING")
		zlicense(src .. "/LICENSES/AFL-2.1.txt")
		zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
		return
	end
	files.remove(launch)
	zcp("${pkgluadir}/hooks/dbus-reload.hook.yaml", "${pkgstore}/hooks/dbus-reload.hook.yaml")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSES/AFL-2.1.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "x11" then
		-- dbus-launch links libX11; nothing else is in this sub-package.
		sh.run([[
			b="$ROOT/usr/bin"
			readelf -d "$b/dbus-launch" | grep -F 'libX11.so'
			test "$(find "$ROOT/usr" -type f | grep -v '/share/licenses/' | wc -l)" -le 2
		]])
		return true
	end
	-- Upstream's test suite, as Arch Linux runs it. Then the staged
	-- dbus-daemon links libapparmor, nothing in main links libX11, and the
	-- staged dbus-daemon runs a private session bus from the staged
	-- configuration and the staged dbus-send asks it for its name.
	meson.test("build")
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		b="$ROOT/usr/bin"
		"$b/dbus-daemon" --version | grep -F "$VER"
		readelf -d "$b/dbus-daemon" | grep -F 'libapparmor.so'
		test ! -e "$b/dbus-launch"
		for f in "$b"/* "$ROOT"/usr/lib/*.so*; do
			if readelf -d "$f" 2>/dev/null | grep -qF 'libX11.so'; then
				echo "$f links libX11" >&2
				exit 1
			fi
		done
		w="$(mktemp -d "$PWD/dbus-test.XXXXXX")"
		cat > "$w/session.conf" <<CONF
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:dir=$w</listen>
  <auth>EXTERNAL</auth>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
CONF
		"$b/dbus-daemon" --config-file="$w/session.conf" --nofork --print-address=3 3> "$w/address" &
		pid=$!
		for _ in $(seq 50); do [ -s "$w/address" ] && break; sleep 0.1; done
		export DBUS_SESSION_BUS_ADDRESS="$(cat "$w/address")"
		"$b/dbus-send" --session --print-reply --dest=org.freedesktop.DBus / \
			org.freedesktop.DBus.ListNames | grep -q '"org.freedesktop.DBus"'
		kill "$pid"
		wait "$pid" || true
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
