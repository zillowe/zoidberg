local version = ZOI.VERSION or "0.9.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file (sha512). Upstream signs nothing; Arch Linux
-- builds the same release from the git tag.
local sha512 =
	"a773fe28e67c7023c180527ad15789fc24e133635e0773a1ccb4a5c619e94102e21a0d2ecb4aae70167782a1e30d36743555c3a26a6796aaf6d6b4912881f6cf"

-- iodine, which tunnels IPv4 through DNS (the iodine client and the
-- iodined server), built with Meson as Arch Linux builds it: zlib,
-- libcap-ng capability checks, systemd socket activation and SELinux
-- (Fedora); plus Arch's iodined service, its /etc/conf.d/iodined settings
-- (files/) and upstream's iodined.socket. Upstream's tests (check) run in
-- test(). NetworkManager's iodine plugin (@core/networkmanager/iodine)
-- runs the client.

metadata({
	name = "iodine",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Tunnel IPv4 data through a DNS server",
	website = "https://code.kryo.se/iodine/",
	git = "https://github.com/yarrick/iodine",
	license = "ISC AND Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Erik Ekman and Bjorn Andersson",
		website = "https://code.kryo.se/iodine/",
	},
	bins = { "iodine", "iodined" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "iodine" },
		hints = { dnf = "iodine", pacman = "iodine", apt = "iodine" },
	},
	backup = { "${usrroot}/etc/conf.d/iodined" },
	tags = { "c", "vpn", "dns", "tunnel", "network", "cli" },
	sources = {
		{
			url = "https://github.com/yarrick/iodine/releases/download/v"
				.. version
				.. "/iodine-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/check",
					"zoi:@core/gcc",
					"zoi:@core/libcap-ng",
					"zoi:@core/libselinux",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libcap-ng",
			"zoi:@core/libselinux",
			"zoi:@core/systemd:libs",
			"zoi:@core/zlib",
		},
	},
})

service({
	units = {
		systemd = { "iodined.service" },
	},
})

local src = "iodine-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dselinux=enabled" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	sh.run(
		[[
		install -Dm644 "$PKGLUADIR/files/iodined.service" -t "$ROOT/usr/lib/systemd/system"
		install -Dm644 "$SRC/doc/iodine-server.socket" "$ROOT/usr/lib/systemd/system/iodined.socket"
		install -Dm644 "$PKGLUADIR/files/iodined.conf.d" "$ROOT/etc/conf.d/iodined"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged programs.
	meson.test("build")
	sh.run(
		[[
		out="$("$ROOT/usr/bin/iodine" -v 2>&1 || true)"
		echo "$out" | grep -qF "$VER"
		readelf -d "$ROOT/usr/bin/iodined" | grep -q 'libsystemd'
		readelf -d "$ROOT/usr/bin/iodined" | grep -q 'libcap-ng'
		test -f "$ROOT/usr/share/man/man8/iodine.8"
		test -f "$ROOT/usr/lib/systemd/system/iodined.socket"
	]],
		{ VER = version }
	)
	return true
end
