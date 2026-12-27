local version = ZOI.VERSION or "0.1.1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.1.1 tag (Arch Linux builds the same tag from
-- git); the hash matches Fedora's sources file (sha512). Upstream signs
-- nothing.
local sha512 =
	"dd06909d56f0c919438e7dd9f1afad137640c86d49fb251023d639d3994beb2ee910c88a33fc725251b496e9e81c3658e1b1e7b942f9eb05e1a95c6a8fff9b05"

-- Intel Low Power Mode Daemon: on hybrid Intel CPUs (Alder Lake and
-- later, Meteor Lake's low-power E-cores) it moves work onto the most
-- efficient cores when the system is lightly loaded, following the
-- workload hints, utilisation and the power source (UPower). Built as
-- Arch Linux builds it: GDBus, libxml2 configuration, libnl for the
-- thermal netlink events, the D-Bus policy in /usr/share, the systemd
-- unit, and Arch's removal of the install hook that would enable the
-- unit at build time; with the platform configuration Arch installs in
-- /etc/intel_lpmd. Fedora 45 installs it by default on Intel laptops.
-- Enable it with `zoi service enable intel-lpmd`.
-- x86 only (Intel CPUs; Arch Linux builds it for x86_64 only).

metadata({
	name = "intel-lpmd",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Intel Low Power Mode Daemon",
	website = "https://github.com/intel/intel-lpmd",
	git = "https://github.com/intel/intel-lpmd",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://github.com/intel/intel-lpmd",
	},
	bins = { "intel_lpmd", "intel_lpmd_control" },
	backup = { "${usrroot}/etc/intel_lpmd/intel_lpmd_config.xml" },
	scope = "system",
	scopes = { "system" },
	-- x86 only (Intel CPUs).
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "intel_lpmd" },
		hints = { dnf = "intel-lpmd", pacman = "intel-lpmd" },
	},
	tags = { "c", "daemon", "power", "intel" },
	sources = {
		{
			url = "https://github.com/intel/intel-lpmd/archive/v" .. version .. ".tar.gz",
			name = "intel-lpmd-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/autoconf-archive",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gtk-doc",
					"zoi:@core/libnl",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@main/upower:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libnl",
			"zoi:@core/libxml2",
			"zoi:@core/systemd:libs",
			"zoi:@main/upower",
		},
	},
})

service({
	units = {
		systemd = { "intel_lpmd.service" },
	},
})

local src = "intel-lpmd-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# As Arch Linux: no install hook (it runs systemctl).
			sed -i '/^install-data-hook:/,+2d' Makefile.am
			NO_CONFIGURE=1 ./autogen.sh
		]],
			{ SRC = src }
		)
	end)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--sbindir=/usr/bin \
			--localstatedir=/var \
			--with-dbus-sys-dir=/usr/share/dbus-1/system.d
		make -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		install -Dm644 -t "$ROOT/etc/intel_lpmd" "$SRC/data/intel_lpmd_config_F18_M1.xml"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README.md")
	zdoc(src .. "/doc/WLT_proxy.md")
end

function test()
	-- Upstream has no tests, and the daemon needs an Intel hybrid CPU and
	-- root: the staged daemon's help, its configuration, unit and D-Bus
	-- policy, and its libraries.
	sh.run([[
		D="$ROOT/usr/bin/intel_lpmd"
		out="$("$D" --help 2>&1 || true)"
		printf '%s\n' "$out" | grep -qi -- '--no-daemon'
		test -f "$ROOT/etc/intel_lpmd/intel_lpmd_config.xml"
		test -f "$ROOT/etc/intel_lpmd/intel_lpmd_config_F18_M1.xml"
		ls "$ROOT"/usr/lib/systemd/system/intel_lpmd.service >/dev/null
		ls "$ROOT"/usr/share/dbus-1/system.d/*lpmd*.conf >/dev/null
		readelf -d "$D" | grep -q 'libupower-glib'
		readelf -d "$D" | grep -q 'libnl'
	]])
	return true
end
