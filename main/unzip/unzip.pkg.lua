local version = ZOI.VERSION or "6.0"
local sha512 = "0694e403ebc57b37218e00ec1a406cae5cc9c5b52b6798e0d4590840b6cdbf9ddc0d9471f67af783e960f8fa2e620394d51384257dca23d06bcd90224a80ce5d"
-- Upstream (Info-ZIP) publishes no signatures. The release is pinned by
-- hash, which matches Arch Linux's PKGBUILD (sha512). Its tarball is named
-- after the version without the dot (unzip60.tar.gz).
local flatver = string.gsub(version, "%.", "")

metadata({
	name = "unzip",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "For extracting and viewing files in .zip archives",
	website = "https://infozip.sourceforge.net/UnZip.html",
	-- Arch Linux lists "custom"; the license is SPDX's Info-ZIP.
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
	bins = { "unzip", "funzip", "unzipsfx", "zipgrep", "zipinfo" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "unzip" },
		hints = { dnf = "unzip", pacman = "unzip" },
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
			-- zipgrep is a shell script.
			"zoi:@core/bash",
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
			"https://downloads.sourceforge.net/infozip/unzip$FLATVER.tar.gz" \
			-o "unzip$FLATVER.tar.gz"
		echo "$SHA512  unzip$FLATVER.tar.gz" | sha512sum -c -
		tar -xf "unzip$FLATVER.tar.gz"
	]],
		opts
	)
	-- As Arch Linux: man pages under share/, and the Fedora fixes (security,
	-- zip bombs, UTF-8 names) plus the two CVE patches Arch Linux carries,
	-- in Arch's order (patches/, checked against Arch's sha512sums).
	cmd(
		[[
		cd "unzip$FLATVER"
		sed -i "/MANDIR =/s#)/#)/share/#" unix/Makefile
		for p in \
			unzip-6.0-exec-shield.patch \
			unzip-6.0-close.patch \
			unzip-6.0-attribs-overflow.patch \
			unzip-6.0-symlink.patch \
			unzip-6.0-format-secure.patch \
			unzip-6.0-valgrind.patch \
			unzip-6.0-x-option.patch \
			unzip-6.0-overflow.patch \
			unzip-6.0-cve-2014-8139.patch \
			unzip-6.0-cve-2014-8140.patch \
			unzip-6.0-cve-2014-8141.patch \
			unzip-6.0-overflow-long-fsize.patch \
			unzip-6.0-heap-overflow-infloop.patch \
			unzip-6.0-alt-iconv-utf8.patch \
			unzip-6.0-alt-iconv-utf8-print.patch \
			0001-Fix-CVE-2016-9844-rhbz-1404283.patch \
			unzip-6.0-timestamp.patch \
			unzip-6.0-cve-2018-1000035-heap-based-overflow.patch \
			unzip-6.0-cve-2018-18384.patch \
			unzip-6.0-COVSCAN-fix-unterminated-string.patch \
			unzip-zipbomb-part1.patch \
			unzip-zipbomb-part2.patch \
			unzip-zipbomb-part3.patch \
			unzip-zipbomb-manpage.patch \
			unzip-zipbomb-part4.patch \
			unzip-zipbomb-part5.patch \
			unzip-zipbomb-part6.patch \
			unzip-zipbomb-part7.patch \
			unzip-zipbomb-switch.patch \
			unzip-6.0_CVE-2021-4217.patch; do
			patch -p1 -i "$PKGLUADIR/patches/$p"
		done
		patch -p1 -F3 -i "$PKGLUADIR/patches/28-cve-2022-0529-and-cve-2022-0530.patch"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD (DEFINES and make arguments from Debian):
	-- bzip2, large file, Unicode and UTF-8 support, built as gnu17.
	cmd(
		[[
		cd "unzip$FLATVER"
		DEFINES="-DACORN_FTYPE_NFS -DWILD_STOP_AT_DIR -DLARGE_FILE_SUPPORT"
		DEFINES="$DEFINES -DUNICODE_SUPPORT -DUNICODE_WCHAR -DUTF8_MAYBE_NATIVE -DNO_LCHMOD"
		DEFINES="$DEFINES -DDATE_FORMAT=DF_YMD -DUSE_BZIP2 -DNOMEMCPY -DNO_WORKING_ISPRINT"
		make -f unix/Makefile prefix=/usr \
			D_USE_BZ2=-DUSE_BZIP2 L_BZ2=-lbz2 \
			LF2="${LDFLAGS:-}" \
			CF="${CFLAGS:-} ${CPPFLAGS:-} -I. $DEFINES -std=gnu17" \
			unzips
	]],
		opts
	)
end

function package()
	-- The Makefile has no DESTDIR support; the staged prefix is passed
	-- instead, as Arch Linux does.
	cmd([[make -C "unzip$FLATVER" -f unix/Makefile prefix="$ROOT/usr" install]], opts)

	zlicense("unzip" .. flatver .. "/LICENSE")
end

function test()
	-- A stored zip archive with one file, hello.txt ("Zoidberg"), written
	-- byte for byte so the test does not need zip.
	cmd(
		[[
		printf 'PK\003\004\024\000\000\000\000\000\000\000\041Pw\242\343\367\011\000\000\000\011\000\000\000\011\000\000\000hello.txtZoidberg\012PK\001\002\024\003\024\000\000\000\000\000\000\000\041Pw\242\343\367\011\000\000\000\011\000\000\000\011\000\000\000\000\000\000\000\000\000\000\000\244\201\000\000\000\000hello.txtPK\005\006\000\000\000\000\001\000\001\000\067\000\000\000\060\000\000\000\000\000' > unzip-test.zip
		"$ROOT/usr/bin/unzip" -tq unzip-test.zip
		"$ROOT/usr/bin/unzip" -p unzip-test.zip hello.txt | grep -qx Zoidberg
		"$ROOT/usr/bin/zipinfo" -1 unzip-test.zip | grep -qx hello.txt
		rm unzip-test.zip
	]],
		opts
	)
	return true
end
