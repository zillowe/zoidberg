local version = ZOI.VERSION or "37"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
local sha512 =
	"9f7c8aa4fabd1fc2da7b521a742874dd0e54f12c24fd5b9a3cbc91e8de05b9d08299cb0b353b923a6b8e33be194222e0242b6ba7cad795a350e7d056b7303e13"
-- Release signing key (David Herrmann), matching Arch Linux's validpgpkeys.
local signing_key = "BE5FBC8C9C1C9F60A4F0AEAE7A4F3A09EBDEFF26"

-- As Arch Linux builds it: audit, the manual pages, Linux 4.17+ features,
-- the console users of the display managers, Arch's two patches, and
-- upstream's test suite. Also two upstream commits after v37 that Rocky
-- Linux backports (patches/0003, 0004): a peer's pidfds count against its
-- file descriptor quota, and the broker raises its file limit to the hard
-- limit so it can serve the configured quotas.
-- Beyond Arch (as Debian builds it): AppArmor mediation (libapparmor), and
-- SELinux as Fedora.

metadata({
	name = "dbus-broker",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Linux D-Bus Message Broker (with the dbus.service units)",
	website = "https://github.com/bus1/dbus-broker/wiki",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Rheinsberg, Tom Gundersen and others",
		website = "https://github.com/bus1/dbus-broker",
	},
	bins = { "dbus-broker", "dbus-broker-launch" },
	-- Arch's dbus-broker + dbus-broker-units: this package owns
	-- dbus.service (system and user), dbus keeps dbus.socket.
	provides = { "dbus-units" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "dbus-broker" },
		hints = { dnf = "dbus-broker", pacman = "dbus-broker" },
	},
	tags = { "c", "daemon", "dbus", "ipc" },
	sources = {
		{
			url = "https://github.com/bus1/dbus-broker/releases/download/v" .. version .. "/dbus-broker-" .. version .. ".tar.xz",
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
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/libcap-ng",
					"zoi:@core/libselinux",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python/docutils",
					"zoi:@core/systemd",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/apparmor:libs",
			"zoi:@core/audit:libs",
			"zoi:@core/dbus",
			"zoi:@core/expat",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libcap-ng",
			"zoi:@core/libselinux",
			"zoi:@core/systemd:libs",
		},
	},
})

local src = "dbus-broker-" .. version

local patches = {
	-- Arch Linux's: dbus.service as a static alias of dbus-broker.service,
	-- and the test suite on newer kernels.
	"0001-units-Enable-statically.patch",
	"0002-test-sockopt-loosen-verification-of-stale-pidfds.patch",
	-- Rocky Linux's backports (upstream c4a3c886 and aaa9fd6b).
	"0003-bus-peer-account-peer-pidfd-on-peers.patch",
	"0004-broker-main-bump-RLIMIT_NOFILE-to-hard-limit.patch",
}

function prepare()
	for _, p in ipairs(patches) do
		sh.run([[cd "$SRC" && patch -Np1 -i "$PKGLUADIR/patches/$PATCH"]], { SRC = src, PATCH = p })
	end
end

function build()
	-- Arch Linux's options, plus AppArmor and SELinux (Fedora).
	meson.setup(src, "build", {
		"-Dapparmor=true",
		"-Daudit=true",
		"-Dselinux=true",
		"-Ddocs=true",
		"-Dlinux-4-17=true",
		"-Dsystem-console-users=gdm,sddm,lightdm,lxdm",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/NEWS.md")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's test suite, as Arch Linux and Rocky Linux run it; then
	-- the staged broker's version, its libapparmor link and units.
	meson.test("build")
	sh.run(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/dbus-broker" --version | grep -F "$VER"
		readelf -d "$ROOT/usr/bin/dbus-broker" | grep -F 'libapparmor.so'
		test -f "$ROOT/usr/lib/systemd/system/dbus-broker.service"
		test -e "$ROOT/usr/lib/systemd/system/dbus.service"
		test -x "$ROOT/usr/bin/dbus-broker-launch"
	]],
		{ VER = version }
	)
	return true
end
