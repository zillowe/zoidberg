local version = ZOI.VERSION or "0.5.18"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's signed release tarball (Arch Linux builds GitHub's archive of
-- the tag and runs ./bootstrap). The hash matches upstream's published
-- munge-0.5.18.tar.xz.sha512 and Gentoo's Manifest.
local sha512 =
	"b7f0badfcde54786e330c8bc3fe625c99818cd154654a111f3a05462b0002394ee7581e7005eae4849bac98f4287650bf38050720bd522aa0a445d118b65bc29"
-- Release signing key (Chris Dunlap), from his GitHub account.
local signing_key = "A441880C3D4C7C36C5DD41E13B7ECB2B30DE0871"

-- Built as Arch Linux builds it (OpenSSL for the cryptography, bzip2 and
-- zlib compression), with Arch's sysusers and tmpfiles rules (files/). As
-- Arch's pacman hook does, a random key is created on first install (with
-- upstream's mungekey) when /etc/munge/munge.key does not exist; the
-- tmpfiles rules give /etc/munge to the munge user.

metadata({
	name = "munge",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Authentication service for creating and validating credentials in HPC clusters",
	website = "https://dun.github.io/munge/",
	git = "https://github.com/dun/munge",
	-- The daemon and tools are GPL-3.0-or-later, libmunge is
	-- LGPL-3.0-or-later.
	license = "GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Chris Dunlap",
		website = "https://github.com/dun",
	},
	bins = { "munge", "munged", "mungekey", "remunge", "unmunge" },
	provides = { "libmunge.so" },
	backup = {
		"${usrroot}/etc/logrotate.d/munge",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmunge.so.2" },
		commands = { "munged" },
		hints = { dnf = "munge", pacman = "munge", apt = "munge" },
	},
	tags = { "c", "daemon", "authentication", "hpc", "security" },
	sources = {
		{
			url = "https://github.com/dun/munge/releases/download/munge-" .. version .. "/munge-" .. version .. ".tar.xz",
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
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/procps-ng",
					"zoi:@core/systemd",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bzip2",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/zlib",
		},
	},
})

hooks({
	post_install = {
		[[
		if [ ! -f /etc/munge/munge.key ] && [ -c /dev/urandom ]; then
			/usr/bin/mungekey --create --keyfile=/etc/munge/munge.key
			chown munge:munge /etc/munge/munge.key 2>/dev/null || true
		fi
		]],
	},
})

local src = "munge-" .. version

function build()
	autotools.configure(src, {
		"--sbindir=/usr/bin",
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--runstatedir=/run",
		"--disable-static",
		"--with-crypto-lib=openssl",
		"--with-systemdunitdir=/usr/lib/systemd/system",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		install -Dm644 "$PKGLUADIR/files/munge.sysusers" "$ROOT/usr/lib/sysusers.d/munge.conf"
		install -Dm644 "$PKGLUADIR/files/munge.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/munge.conf"
		chmod 0700 "$ROOT/etc/munge"
		chmod 0711 "$ROOT/var/lib/munge"
		chmod 0700 "$ROOT/var/log/munge"
	]])
	-- As Arch Linux: /run/munge comes from the tmpfiles rules. No SysV
	-- init script or its settings, if configure found a place for them
	-- (as Gentoo).
	sh.run([[rm -rf "$ROOT/run" "$ROOT/var/run" "$ROOT/etc/init.d" "$ROOT/etc/default" "$ROOT/etc/sysconfig"]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test()
	-- Upstream's test suite (sharness: munged started in a scratch
	-- directory, credentials encoded and decoded, keys created with
	-- mungekey), then the staged files.
	sh.run(
		[[
		w="$(mktemp -d "$PWD/munge-test.XXXXXX")"
		make -C "$SRC" check root="$w" VERBOSE=t verbose=t
		rm -rf "$w"
		test -f "$ROOT/usr/lib/systemd/system/munge.service"
		test -x "$ROOT/usr/bin/mungekey"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" munge
	]],
		{ SRC = src }
	)
	return true
end
