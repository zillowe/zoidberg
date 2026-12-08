local version = ZOI.VERSION or "3.0"
local sha512 = "c1c3d62bf1426476c0f9919b568013d6d7b03514912035f09ee283226d94c978791ad2af5310021e96c4c2bf320bfc9d0b8f4045c48e4667e034d98197e1a9b3"
-- Upstream (Info-ZIP) publishes no signatures. The release is pinned by
-- hash, which matches Arch Linux's PKGBUILD (sha256). Its tarball is named
-- after the version without the dot (zip30.tar.gz).
local flatver = string.gsub(version, "%.", "")

metadata({
	name = "zip",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Compressor/archiver for creating and modifying zipfiles",
	website = "https://infozip.sourceforge.net/Zip.html",
	-- Arch Linux lists LicenseRef-Info-ZIP; the license is SPDX's Info-ZIP.
	license = "Info-ZIP",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Info-ZIP",
		website = "https://infozip.sourceforge.net",
	},
	bins = { "zip", "zipcloak", "zipnote", "zipsplit" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "zip" },
		hints = { dnf = "zip", pacman = "zip" },
	},
	tags = { "c", "cli", "zip", "archive" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bzip2",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { FLATVER = flatver, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://downloads.sourceforge.net/infozip/zip$FLATVER.tar.gz" \
			-o "zip$FLATVER.tar.gz"
		echo "$SHA512  zip$FLATVER.tar.gz" | sha512sum -c -
		tar -xf "zip$FLATVER.tar.gz"
	]],
		opts
	)
	-- As Arch Linux: the build flags reach the Makefile, the C89 code
	-- builds as gnu89, and the Fedora and Debian fixes Arch applies
	-- (patches/, checked against Arch's sha256sums). The linker flags are
	-- quoted in configure, where Arch's unquoted substitution would split
	-- flags containing spaces.
	cmd(
		[[
		cd "zip$FLATVER"
		sed -e "/^CFLAGS_NOOPT =/s/\$/ ${CPPFLAGS:-} ${CFLAGS:-}/" -i unix/Makefile
		sed -e 's/CC=gcc/CC="gcc -std=gnu89"/' -i unix/Makefile
		sed -e "s/^LFLAGS1=''/LFLAGS1='${LDFLAGS:-}'/" -i unix/configure
		for p in \
			zip-3.0-currdir.patch \
			zip-3.0-exec-shield.patch \
			zip-3.0-format-security.patch \
			zipnote.patch \
			buffer_overflow.patch \
			buffer-overflow-cve-2018-13410.patch \
			fix-command-injection.patch; do
			patch -p1 -i "$PKGLUADIR/patches/$p"
		done
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD, including its serial make (!makeflags).
	cmd(
		[[
		cd "zip$FLATVER"
		make -j1 -f unix/Makefile prefix=/usr generic_gcc
	]],
		opts
	)
end

function package()
	-- The Makefile has no DESTDIR support; the staged prefix is passed
	-- instead, as Arch Linux does.
	cmd(
		[[
		cd "zip$FLATVER"
		make -j1 -f unix/Makefile \
			prefix="$ROOT/usr" \
			MANDIR="$ROOT/usr/share/man/man1" \
			install
	]],
		opts
	)

	zlicense("zip" .. flatver .. "/LICENSE")
end

function test()
	cmd(
		[[
		mkdir -p zip-test
		echo 'Zoidberg zip test' > zip-test/hello.txt
		"$ROOT/usr/bin/zip" -q -r zip-test.zip zip-test
		"$ROOT/usr/bin/zip" -sf zip-test.zip | grep -q 'zip-test/hello.txt'
		rm -r zip-test zip-test.zip
	]],
		opts
	)
	return true
end
