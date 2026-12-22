local version = ZOI.VERSION or "1.14.6"
-- mandoc releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD; its sha256 matches Arch Linux's PKGBUILD.
local sha512 = "54286070812a47b629f68757046d3c9a1bdd2b5d1c3b84a5c8e4cb92f1331afa745443f7238175835d8cfbe5b8dd442e00c75c3a5b5b8f8efd8d2ec8f636dad4"

metadata({
	name = "mandoc",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A suite of tools compiling mdoc and man",
	website = "https://mandoc.bsd.lv",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The mandoc developers",
		website = "https://mandoc.bsd.lv",
	},
	bins = { "apropos", "demandoc", "makewhatis", "man", "mandoc", "msoelim", "whatis" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mandoc" },
		hints = { dnf = "mandoc", pacman = "mandoc" },
	},
	-- As Arch Linux: mandoc is a man implementation; man, apropos, whatis
	-- and their pages are also man-db's.
	conflicts = { "man-db" },
	tags = { "c", "cli", "man", "documentation" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/less",
					"zoi:@core/make",
					-- upstream's regression suite, run by test()
					"zoi:@core/perl",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/zlib",
		},
		optional = {
			"zoi:@core/less:default pager",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- configure.local is Arch Linux's: its paths, and pages renamed where
	-- they would conflict with man-pages and groff.
	cmd(
		[[
		# mandoc.bsd.lv drops TLS handshakes with the large post-quantum key
		# shares current curl offers, so classic curves are asked for. Plain
		# HTTP is the fallback; the hash below checks the tarball either way.
		curl -sSfL --retry 3 --retry-all-errors --curves X25519:P-256 \
			"https://mandoc.bsd.lv/snapshots/mandoc-$VER.tar.gz" -o "mandoc-$VER.tar.gz" ||
			curl -sSfL --retry 3 --retry-all-errors \
				"http://mandoc.bsd.lv/snapshots/mandoc-$VER.tar.gz" -o "mandoc-$VER.tar.gz"
		echo "$SHA512  mandoc-$VER.tar.gz" | sha512sum -c -
		tar -xf "mandoc-$VER.tar.gz"
		cp "$PKGLUADIR/files/configure.local" "mandoc-$VER/"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "mandoc-$VER"
		# As Arch Linux: configure resets CFLAGS and LDFLAGS and reads them
		# only from configure.local, so the build's flags are added there.
		printf "CFLAGS='%s'\nLDFLAGS='%s'\n" "${CFLAGS:-}" "${LDFLAGS:-}" >> configure.local
		./configure
		make
	]],
		opts
	)
end

function package()
	-- As Arch Linux, a daily timer keeps the apropos/whatis database
	-- up to date.
	cmd(
		[[
		cd "mandoc-$VER"
		DESTDIR="$ROOT" make install
		units="$ROOT/usr/lib/systemd/system"
		install -D -m644 -t "$units" "$PKGLUADIR/files/mandoc.service" "$PKGLUADIR/files/mandoc.timer"
		install -dm755 "$units/timers.target.wants"
		ln -s ../mandoc.timer "$units/timers.target.wants/mandoc.timer"
	]],
		opts
	)
	zlicense("mandoc-" .. version .. "/LICENSE")
end

function test()
	-- Upstream's regression suite (every parser and output mode against
	-- its expected output); then the staged makewhatis indexes a page in a
	-- hierarchy of its own, apropos finds it, and mandoc formats and lints
	-- it.
	cmd(
		[[
		make -C "mandoc-$VER" regress
		B="$ROOT/usr/bin"
		"$B/mandoc" -T ascii "$ROOT/usr/share/man/man1/mandoc.1" | grep -q MANDOC
		test -f "$ROOT/usr/share/man/man7/mandoc_man.7"
		test -x "$B/msoelim"
		w="$(mktemp -d "$PWD/mandoc-test.XXXXXX")"
		mkdir -p "$w/man/man1"
		cat > "$w/man/man1/zoitest.1" <<'MAN'
.Dd December 18, 2026
.Dt ZOITEST 1
.Os
.Sh NAME
.Nm zoitest
.Nd checks the staged mandoc
.Sh DESCRIPTION
Zoidberg was here.
MAN
		"$B/mandoc" -T lint -W error "$w/man/man1/zoitest.1"
		"$B/mandoc" -T ascii "$w/man/man1/zoitest.1" | grep -qF 'Zoidberg was here.'
		"$B/makewhatis" "$w/man"
		test -s "$w/man/mandoc.db"
		"$B/apropos" -M "$w/man" zoitest | grep -qF 'checks the staged mandoc'
		rm -rf "$w"
	]],
		opts
	)
	return true
end
