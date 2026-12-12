local version = ZOI.VERSION or "3.22.0"
local sha512 = "16fd95b4daef779212008c4a968c7a7130be8d550f58531d24fc04599cb9adff6323a745725b3b14d7312ad36cb6646fe33a3defdb5b70cda2cec9646aab066a"
-- Release signing key (Christian Göttsche), as listed by Arch Linux.
local signing_key = "8ECCDF12100AD84DA2EE7EBFC78CE737A3C3E28E"

metadata({
	name = "logrotate",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Rotates system logs automatically",
	website = "https://github.com/logrotate/logrotate",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The logrotate contributors",
		website = "https://github.com/logrotate/logrotate",
	},
	bins = { "logrotate" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "logrotate" },
		hints = { dnf = "logrotate", pacman = "logrotate" },
	},
	backup = {
		"${usrroot}/etc/logrotate.conf",
	},
	tags = { "c", "cli", "logging" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/popt",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl",
			"zoi:@core/glibc",
			"zoi:@core/gzip",
			"zoi:@core/popt",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "logrotate-" .. version .. ".tar.xz"
	cmd(
		[[
		base="https://github.com/logrotate/logrotate/releases/download/$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/logrotate-$VER.tar.xz" -o "logrotate-$VER.tar.xz"
		curl -sSfL --retry 3 --retry-all-errors "$base/logrotate-$VER.tar.xz.asc" -o "logrotate-$VER.tar.xz.asc"
		echo "$SHA512  logrotate-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd(
		[[
		tar -xf "logrotate-$VER.tar.xz"
		cd "logrotate-$VER"
		# As Arch Linux: test 0110 is skipped.
		echo '#!/bin/true' > test/test-0110.sh
		# The timer is enabled through a static symlink below, so it needs
		# no [Install] section.
		sed -i '/^\[Install\]$/,$d' examples/logrotate.timer
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD; mail goes through s-nail's mail.
	cmd(
		[[
		cd "logrotate-$VER"
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--mandir=/usr/share/man \
			--with-compress-command=/usr/bin/gzip \
			--with-uncompress-command=/usr/bin/gunzip \
			--with-default-mail-command=/usr/bin/mail \
			--with-acl
		make
		make test
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "logrotate-$VER"
		make DESTDIR="$ROOT" install

		install -dm755 "$ROOT/etc/logrotate.d"
		install -Dm644 "$PKGLUADIR/files/logrotate.conf" "$ROOT/etc/logrotate.conf"

		# The daily timer, enabled by default as in Arch Linux.
		units="$ROOT/usr/lib/systemd/system"
		install -Dm644 examples/logrotate.timer "$units/logrotate.timer"
		install -Dm644 examples/logrotate.service "$units/logrotate.service"
		install -dm755 "$units/timers.target.wants"
		ln -s ../logrotate.timer "$units/timers.target.wants/logrotate.timer"
	]],
		opts
	)

	zlicense("logrotate-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/logrotate" --version]], opts)
	return true
end
