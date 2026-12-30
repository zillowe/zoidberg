local version = ZOI.VERSION or "2.13.3"
local sha512 = "e97bf13f0e37e4f7cb3d7ee7c32cf87874d311e17c4658ff050bfe34ec1cf5028dee254afa97aa6e49f096099f6b0a82266f277d1465edc416bb139e0fef474f"
-- Release signing key (Colin Watson), from upstream's published keys.
local signing_key = "AC0A4FF12611B6FCCF01C111393587D97D86500B"

metadata({
	name = "man-db",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "A utility for reading man pages",
	website = "https://man-db.gitlab.io/man-db/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Colin Watson",
		website = "https://man-db.gitlab.io/man-db/",
	},
	bins = { "man", "apropos", "whatis", "mandb" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "man" },
		hints = { dnf = "man-db", pacman = "man-db" },
	},
	tags = { "c", "cli", "man", "documentation" },
	sources = {
		{
			url = {
				"https://download.savannah.nongnu.org/releases/man-db/man-db-" .. version .. ".tar.xz",
				"https://download-mirror.savannah.gnu.org/releases/man-db/man-db-" .. version .. ".tar.xz",
			},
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
					"zoi:@core/gcc",
					"zoi:@core/gdbm",
					"zoi:@core/groff",
					"zoi:@core/libpipeline",
					"zoi:@core/libseccomp",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gdbm",
			"zoi:@core/glibc",
			"zoi:@core/groff",
			"zoi:@core/less",
			"zoi:@core/libpipeline",
			"zoi:@core/libseccomp",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "man-db-$VER"
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--sysconfdir=/etc \
			--libexecdir=/usr/lib \
			--with-systemdsystemunitdir=/usr/lib/systemd/system \
			--with-db=gdbm \
			--disable-setuid \
			--enable-cache-owner=root \
			--enable-mandirs=GNU \
			--with-sections="1 1p n l 8 3 3p 0 0p 2 3type 5 4 9 6 7"
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "man-db-$VER"
		make DESTDIR="$ROOT" install
		# Part of groff
		rm -f "$ROOT/usr/bin/zsoelim" "$ROOT/usr/share/man/man1/zsoelim.1"
		# Once a day, for what the hook's run came too early for.
		test -f "$ROOT/usr/lib/systemd/system/man-db.timer"
		mkdir -p "$ROOT/usr/lib/systemd/system/timers.target.wants"
		ln -s ../man-db.timer "$ROOT/usr/lib/systemd/system/timers.target.wants/man-db.timer"
	]],
		opts
	)
	-- COPYING is GPL-3; the GPL-2 text man-db is licensed under and the
	-- LGPL-2.1 of its bundled library code live in docs/.
	local src = "man-db-" .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/docs/COPYING.GPLv2")
	zlicense(src .. "/docs/COPYING.LIB")
	-- Keeps the index `apropos` and `whatis` read up to date.
	zcp("${pkgluadir}/hooks/man-db.hook.yaml", "${pkgstore}/hooks/man-db.hook.yaml")
end

function test()
	-- Upstream's test suite, as Arch Linux's check() runs it. Then the
	-- staged tools work on a manual hierarchy of their own: mandb indexes
	-- a page, whatis and apropos find it, and man formats it (through the
	-- build's groff). libman and libmandb are private, in /usr/lib/man-db.
	-- man-db's seccomp sandbox is off: the build's container may refuse it.
	cmd(
		[[
		make -C "man-db-$VER" check
		test -f "$ROOT/etc/man_db.conf"
		export LD_LIBRARY_PATH="$ROOT/usr/lib/man-db" MAN_DISABLE_SECCOMP=1
		# As upstream's tests: no system-wide manpath besides this file.
		export MAN_TEST_DISABLE_SYSTEM_CONFIG=1
		B="$ROOT/usr/bin"
		"$B/man" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/man-db-test.XXXXXX")"
		mkdir -p "$w/man/man1"
		cat > "$w/man/man1/zoitest.1" <<'MAN'
.TH ZOITEST 1
.SH NAME
zoitest \- checks the staged man\-db
.SH DESCRIPTION
Zoidberg was here.
MAN
		: > "$w/man_db.conf"
		"$B/mandb" -q -C "$w/man_db.conf" "$w/man"
		test -e "$w/man/index.db"
		"$B/whatis" -C "$w/man_db.conf" -M "$w/man" zoitest | grep -qF 'checks the staged man-db'
		"$B/apropos" -C "$w/man_db.conf" -M "$w/man" 'staged man' | grep -q '^zoitest '
		MANWIDTH=80 "$B/man" -C "$w/man_db.conf" -M "$w/man" -P cat zoitest | grep -qF 'Zoidberg was here.'
		rm -rf "$w"
	]],
		opts
	)
	return true
end
