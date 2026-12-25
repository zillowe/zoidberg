local version = ZOI.VERSION or "0.103"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; upstream publishes no release tarball,
-- checksum or signature, so the hash is of the archive as downloaded.
local sha256 = "47499f3ce87a832840884dcf3eedbec8c039f472fe921a5378e3b206a3fc1a32"

-- The library @core/open-iscsi finds targets with through an iSNS server,
-- with that server (isnsd), the discovery daemon (isnsdd) and their client
-- (isnsadm). As Arch Linux builds it: with OpenSSL, without OpenSLP.

metadata({
	name = "open-isns",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Internet Storage Name Service (iSNS) library, server and client",
	website = "https://github.com/open-iscsi/open-isns",
	git = "https://github.com/open-iscsi/open-isns",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Olaf Kirch, Lee Duncan and the open-isns contributors",
		website = "https://github.com/open-iscsi/open-isns",
	},
	bins = { "isnsadm", "isnsd", "isnsdd" },
	provides = { "libisns.so" },
	backup = {
		"${usrroot}/etc/isns/isnsadm.conf",
		"${usrroot}/etc/isns/isnsd.conf",
		"${usrroot}/etc/isns/isnsdd.conf",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		libs = { "libisns.so.0" },
		hints = { dnf = "isns-utils-libs", pacman = "open-isns" },
	},
	tags = { "c", "library", "iscsi", "storage", "network" },
	sources = {
		{
			url = "https://github.com/open-iscsi/open-isns/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "open-isns-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/openssl",
		},
	},
})

service({
	units = {
		systemd = { "isnsd.service" },
	},
})

local src = "open-isns-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			sed -i 's#/usr/sbin/#/usr/bin/#' "$SRC/isnsd.service"
			sed -i 's#/var/run/#/run/#' "$SRC/isnsd.socket"
		]],
			{ SRC = src }
		)
		meson.setup(src, "build", {
			"-Dsecurity=enabled",
			"-Dslp=disabled",
			"-Drundir=/run",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	-- The server's database: systemd creates it.
	sh.run([[
		rmdir "$ROOT/var/lib/isns" "$ROOT/var/lib" "$ROOT/var"
		install -d "$ROOT/usr/lib/tmpfiles.d"
		echo 'd /var/lib/isns 0700 root root -' > "$ROOT/usr/lib/tmpfiles.d/open-isns.conf"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test of the daemon needs a network and host names, so only
	-- the library's own test runs, then the staged programs.
	meson.test("build", { "test bitvector" })
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		test -e "$ROOT/usr/lib/libisns.so.0"
		test -f "$ROOT/usr/include/libisns/isns.h"
		readelf -d "$ROOT/usr/lib/libisns.so.0" | grep -q 'libcrypto'
		if ldd "$ROOT/usr/bin/isnsd" | grep 'not found'; then exit 1; fi
		grep -q '^ExecStart=/usr/bin/isnsd ' "$ROOT/usr/lib/systemd/system/isnsd.service"
		if grep -r '/var/run' "$ROOT/usr/lib/systemd"; then exit 1; fi
	]])
	return true
end
