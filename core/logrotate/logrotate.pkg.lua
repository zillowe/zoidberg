local version = ZOI.VERSION or "3.22.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 = "16fd95b4daef779212008c4a968c7a7130be8d550f58531d24fc04599cb9adff6323a745725b3b14d7312ad36cb6646fe33a3defdb5b70cda2cec9646aab066a"
-- Release signing key (Christian Göttsche), as listed by Arch Linux.
local signing_key = "8ECCDF12100AD84DA2EE7EBFC78CE737A3C3E28E"

metadata({
	name = "logrotate",
	repo = "core",
	version = version,
	revision = "3",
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
	sources = {
		{
			url = "https://github.com/logrotate/logrotate/releases/download/"
				.. version
				.. "/logrotate-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/acl:dev",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/libselinux",
					"zoi:@core/make",
					"zoi:@core/popt",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl:libs",
			"zoi:@core/glibc",
			"zoi:@core/gzip",
			"zoi:@core/libselinux",
			"zoi:@core/popt",
		},
	},
})

local src = "logrotate-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# As Arch Linux: test 0110 is skipped.
			echo '#!/bin/true' > test/test-0110.sh
			# The timer is enabled through a static symlink below, so it
			# needs no [Install] section.
			sed -i '/^\[Install\]$/,$d' examples/logrotate.timer
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Options follow Arch Linux's PKGBUILD; mail goes through s-nail's mail.
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure \
				--prefix=/usr \
				--sbindir=/usr/bin \
				--mandir=/usr/share/man \
				--with-compress-command=/usr/bin/gzip \
				--with-uncompress-command=/usr/bin/gunzip \
				--with-default-mail-command=/usr/bin/mail \
				--with-acl \
				--with-selinux
			make
		]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run(
		[[
		cd "$SRC"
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
		{ SRC = src }
	)

	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite, as Arch Linux's check() runs it; then the
	-- staged logrotate rotates a log with a configuration of its own
	-- (compressing the old log, keeping two) and records it in its state
	-- file.
	sh.run(
		[[
		make -C "$SRC" test
		L="$ROOT/usr/bin/logrotate"
		"$L" --version | grep -qF "logrotate $VER"
		w="$(mktemp -d "$PWD/logrotate-test.XXXXXX")"
		echo first > "$w/app.log"
		cat > "$w/conf" <<EOF
$w/app.log {
	rotate 2
	compress
	missingok
}
EOF
		"$L" -f -s "$w/state" "$w/conf"
		test ! -s "$w/app.log"
		test "$(gzip -dc "$w/app.log.1.gz")" = first
		grep -qF "$w/app.log" "$w/state"
		rm -rf "$w"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
