local version = ZOI.VERSION or "0.19"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball from kernel.org, pinned by hash: kernel.org's
-- signed checksum list for the directory (sha256sums.asc) has this sha256.
-- kernel.org signs the uncompressed tar (.tar.sign), which Zoi cannot
-- check against the compressed file. Arch Linux builds the same release
-- from the git tag.
local sha256 = "d9778423e7ad20cea14232dfec97bb92213ab7e05c6aef817eb6d97a9437e7c5"

-- PACrunner, the D-Bus daemon that evaluates proxy auto-configuration
-- (PAC) scripts for NetworkManager and libproxy's pacrunner backend, as
-- Arch Linux builds it: the Duktape JavaScript engine, linked against the
-- system's libduktape with Arch's patch (patches/), and curl to download
-- PAC files; plus Arch's systemd unit and D-Bus activation file (files/).
-- The patch changes the build system, so autoreconf runs. Upstream's unit
-- tests need CUnit, which is not packaged (Arch Linux does not run them
-- either).

metadata({
	name = "pacrunner",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Proxy configuration daemon",
	website = "https://git.kernel.org/pub/scm/network/connman/pacrunner.git",
	git = "https://git.kernel.org/pub/scm/network/connman/pacrunner.git",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation and the PACrunner contributors",
		website = "https://git.kernel.org/pub/scm/network/connman/pacrunner.git",
	},
	bins = { "manual-proxy-test", "pacrunner", "proxy" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pacrunner" },
		hints = { pacman = "pacrunner", apt = "pacrunner" },
	},
	tags = { "c", "daemon", "proxy", "pac", "network", "dbus" },
	sources = {
		{
			url = "https://mirrors.edge.kernel.org/pub/linux/network/connman/pacrunner-" .. version .. ".tar.xz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/curl",
					"zoi:@core/dbus",
					"zoi:@core/duktape",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/dbus",
			"zoi:@core/duktape",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
		},
	},
})

local src = "pacrunner-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/0001-Link-duktape-dynamically.patch"
			autoreconf -fi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--sbindir=/usr/bin",
			"--libexecdir=/usr/lib",
			"--with-dbusconfdir=/usr/share",
			"--enable-pie",
			"--enable-duktape",
			"--enable-curl",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	sh.run([[
		install -Dm644 "$PKGLUADIR/files/pacrunner.service" -t "$ROOT/usr/lib/systemd/system"
		install -Dm644 "$PKGLUADIR/files/org.pacrunner.service" -t "$ROOT/usr/share/dbus-1/system-services"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[[
		"$ROOT/usr/bin/pacrunner" --version | grep -qF "$VER"
		readelf -d "$ROOT/usr/bin/pacrunner" | grep -q 'libduktape'
		readelf -d "$ROOT/usr/bin/pacrunner" | grep -q 'libcurl'
		test -f "$ROOT/usr/share/dbus-1/system.d/pacrunner.conf"
		grep -q 'SystemdService=pacrunner.service' "$ROOT/usr/share/dbus-1/system-services/org.pacrunner.service"
		test -f "$ROOT/usr/lib/systemd/system/pacrunner.service"
	]],
		{ VER = version }
	)
	return true
end
