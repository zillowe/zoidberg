local version = ZOI.VERSION or "3.27.1"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, hashed from a download (Arch Linux builds the
-- same tag from git). Upstream publishes no signature.
local sha512 =
	"f7fd3515e58261c5695877d9c44e880b95a44b792c0b229bfccf6d93d9307d77c73a02453171de5a1c0b4404b47110501929786e78c209ef441fbb89c0d19fae"

-- Network Block Device: nbd-server exports files and devices, nbd-client
-- attaches them as /dev/nbdN (mkparlex serve can boot the live system over
-- NBD). As Arch Linux builds it: syslog support, Arch's fixes (patches/:
-- the daemonize() rewrite reverted, and nbd-client's device and --help
-- parsing fixed), its unit, sysusers file, sample configuration and manual
-- pages (DocBook 4.5 SGML through docbook2man). Rocky Linux leaves it to
-- EPEL.

metadata({
	name = "nbd",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Network Block Device: export and attach block devices over the network",
	website = "https://nbd.sourceforge.io/",
	git = "https://github.com/NetworkBlockDevice/nbd",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Wouter Verhelst and the NBD contributors",
		website = "https://github.com/NetworkBlockDevice/nbd",
	},
	bins = { "nbd-client", "nbd-server", "nbd-trdump", "nbd-trplay" },
	backup = { "${usrroot}/etc/nbd-server/config" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "nbd-client", "nbd-server" },
		hints = { dnf = "nbd", pacman = "nbd", apt = "nbd-client" },
	},
	tags = { "c", "daemon", "cli", "networking", "storage" },
	sources = {
		{
			url = "https://github.com/NetworkBlockDevice/nbd/releases/download/nbd-" .. version .. "/nbd-" .. version .. ".tar.xz",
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
					"zoi:@core/bison",
					-- the manual pages: docbook2man, the DocBook 4.5 DTD and
					-- sgmlspl
					"zoi:@core/docbook-sgml",
					"zoi:@core/docbook-utils",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/gnutls",
					"zoi:@core/libnl",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/perl/sgmls",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@core/libnl",
		},
	},
})

local src = "nbd-" .. version

function prepare()
	once.run("prepared", function()
		-- Arch Linux's fixes; the revert touches a Makefile.am, so the
		-- build files are regenerated (as Arch does).
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -R -i "$PKGLUADIR/patches/revert-0001-reimplement-daemonize.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0002-fix-nbd-device-parsing.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0003-fix-help-parsing.patch"
			# configure takes its version from git describe, which a release
			# archive has no history for ("0.unknown"): the release's own.
			printf '#!/bin/sh\necho %s\n' "$VER" > support/genver.sh
			autoreconf -fi
		]],
			{ SRC = src, VER = version }
		)
	end)
end

function build()
	-- No central SGML catalog is registered (see sgml-common): jw, behind
	-- docbook2man, then uses every catalog under /usr/share/sgml, which
	-- finds the DocBook 4.5 DTD and the ISO entity sets.
	once.run("built", function()
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--sysconfdir=/etc",
			"--enable-syslog",
			"--enable-manpages",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	sh.run(
		[[
		install -Dm644 "$SRC/systemd/nbd@.service" "$ROOT/usr/lib/systemd/system/nbd@.service"
		install -Dm644 "$PKGLUADIR/files/nbd.service" "$ROOT/usr/lib/systemd/system/nbd.service"
		install -Dm644 "$PKGLUADIR/files/config" "$ROOT/etc/nbd-server/config"
		install -Dm644 "$PKGLUADIR/files/nbd.sysusers" "$ROOT/usr/lib/sysusers.d/nbd.conf"
		install -Dm644 "$SRC/doc/README" "$ROOT/usr/share/doc/nbd/README"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (server and client over the network, without the
	-- kernel's nbd module), one at a time: they listen on fixed ports. Their
	-- clients print a progress counter, megabytes of it, so the output goes
	-- to a file: the summary is shown, and on failure the tests' logs
	-- without the counter. Then the staged programs run.
	sh.run(
		[[
		if ! make -C "$SRC" check >check.log 2>&1; then
			tr '\015' '\012' <check.log | grep -v 'Requests:' | tail -n 150
			# automake's harness: a .trs per test, its output in the .log.
			grep -lE '^:test-result: (FAIL|ERROR)' $(find "$SRC/tests" -name '*.trs') |
				while read -r trs; do
					echo "==== ${trs%.trs}.log"
					tr '\015' '\012' <"${trs%.trs}.log" | grep -v 'Requests:' | tail -n 80
				done
			exit 1
		fi
		grep -E '^(PASS|FAIL|SKIP|XFAIL|XPASS|ERROR|# [A-Z]+:)' check.log
		rm -f check.log
		# nbd-client's usage exits with an error, so the output is checked,
		# not the status.
		out="$("$ROOT/usr/bin/nbd-server" --version 2>&1)"
		case "$out" in *"$VER"*) ;; *) echo "nbd-server --version: $out"; exit 1 ;; esac
		for m in man1/nbd-server.1 man1/nbd-trdump.1 man1/nbd-trplay.1 \
			man5/nbd-server.5 man5/nbdtab.5 man8/nbd-client.8; do
			grep -q '^\.TH' "$ROOT/usr/share/man/$m"
		done
		out="$("$ROOT/usr/bin/nbd-client" --help 2>&1 || true)"
		case "$out" in *Usage:*) ;; *) echo "nbd-client --help: $out"; exit 1 ;; esac
	]],
		{ SRC = src, VER = version }
	)
	return true
end
