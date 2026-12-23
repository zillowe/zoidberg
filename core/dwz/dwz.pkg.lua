local version = ZOI.VERSION or "0.17"
local sh = REQUIRE("sh")
-- Release signing key (Mark J. Wielaard), as Fedora's keyring for dwz.
local signing_key = "28FF4B30A88D5523A7E2CBA20376A15C6FFC11CD"
-- Matches Fedora's sources file (sha512). dwz is not in Arch Linux's
-- repositories (its AUR package builds the git tag).
local sha512 =
	"e1bc7ef7e943ef192e2b1c31033c8f1fe9cf90fcb90bdde13d8a2e38c0255bb0158569a854ef818b44c889df46be7e1adc1ae9e346c1cb80e8a26b842c8ec03e"

-- As Fedora builds it: the DWARF optimizer that shrinks debug information
-- by removing duplicates (debugedit's find-debuginfo runs it, --run-dwz),
-- with xxhash, Fedora's patch (upstream commit 4d8f3bb6: clean up after the
-- allocatable-section error) and upstream's DejaGnu test suite.

metadata({
	name = "dwz",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "DWARF optimization and duplicate removal tool",
	website = "https://sourceware.org/dwz/",
	git = "https://sourceware.org/git/dwz.git",
	license = "GPL-2.0-or-later AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jakub Jelinek and the dwz contributors",
		website = "https://sourceware.org/dwz/",
	},
	bins = { "dwz" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "dwz" },
		hints = { dnf = "dwz", apt = "dwz" },
	},
	tags = { "c", "cli", "debugging", "dwarf", "elf" },
	sources = {
		{
			url = "https://sourceware.org/ftp/dwz/releases/dwz-" .. version .. ".tar.xz",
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
					"zoi:@core/elfutils",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/xxhash",
					-- the test suite
					"zoi:@core/dejagnu",
					"zoi:@core/gdb",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/elfutils:libelf",
			"zoi:@core/glibc",
		},
	},
})

-- The tarball unpacks to dwz/.
local src = "dwz"

function prepare()
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/0001-dwz-cleanup-allocatable-section-after-non-allocatabl.patch"
	]],
		{ SRC = src }
	)
end

function build()
	sh.run(
		[[
		make -C "$SRC" -j"$(nproc)" srcdir="$PWD/$SRC" prefix=/usr mandir=/usr/share/man bindir=/usr/bin
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC" srcdir="$PWD/$SRC" DESTDIR="$ROOT" prefix=/usr mandir=/usr/share/man bindir=/usr/bin install
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING3")
	zlicense(src .. "/COPYING.RUNTIME")
end

function test()
	-- Upstream's suite, as Fedora runs it (its test programs are built
	-- without the build's flags): it runs dwz on real binaries and checks
	-- them with gdb.
	sh.run(
		[[
		(cd "$SRC" && CFLAGS="" LDFLAGS="" srcdir="$PWD" make check) || { cat "$SRC/dwz.log"; false; }
		"$ROOT/usr/bin/dwz" --version | grep -q "$VER"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
