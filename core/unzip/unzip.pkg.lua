local version = ZOI.VERSION or "6.0"
local sha512 = "0694e403ebc57b37218e00ec1a406cae5cc9c5b52b6798e0d4590840b6cdbf9ddc0d9471f67af783e960f8fa2e620394d51384257dca23d06bcd90224a80ce5d"
-- Info-ZIP publishes no signatures. The hash matches Arch Linux's sha512sums
-- for unzip60.tar.gz.
--
-- UnZip 6.0 (2009) is Info-ZIP's last release. The patches are the ones
-- Arch Linux applies (unzip 6.0-23), in its order: Fedora's security fixes
-- (CVE-2014-8139/8140/8141, CVE-2016-9844, CVE-2018-1000035, CVE-2018-18384,
-- the zip bomb detection) and others, then Arch Linux's own fixes for
-- CVE-2021-4217 and CVE-2022-0529/0530. Each was checked against Arch
-- Linux's sha512sums before it was committed.

metadata({
	name = "unzip",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "For extracting and viewing files in .zip archives",
	website = "https://infozip.sourceforge.net/UnZip.html",
	license = "Info-ZIP",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Info-ZIP",
		website = "https://infozip.sourceforge.net/",
	},
	bins = { "funzip", "unzip", "unzipsfx", "zipgrep", "zipinfo" },
	replaces = { "@main/unzip<=6.0" },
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
	tags = { "zip", "archive", "compression", "cli" },
	sources = {
		{
			url = {
				-- Debian's copy is the same file; SourceForge sometimes sends
				-- a broken one.
				"https://deb.debian.org/debian/pool/main/u/unzip/unzip_" .. version .. ".orig.tar.gz",
				"https://downloads.sourceforge.net/infozip/unzip" .. (version:gsub("%.", "")) .. ".tar.gz",
				"https://sourceforge.net/projects/infozip/files/UnZip%206.x%20%28latest%29/UnZip%20"
					.. version
					.. "/unzip"
					.. (version:gsub("%.", ""))
					.. ".tar.gz",
			},
			sha512 = sha512,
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
					"zoi:@core/patch",
					"zoi:@core/sed",
					"zoi:@core/tar",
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
local opts = {
	check = true,
	env = { VER = version },
}

function prepare()
	cmd(
		[[
		cd unzip60
		# As Arch Linux: manual pages in /usr/share/man.
		sed -i "/MANDIR =/s#)/#)/share/#" unix/Makefile
		for p in "$PKGLUADIR"/patches/*.patch; do
			case "$p" in
			# Arch Linux applies this one with fuzz 3.
			*/0031-*) patch -Np1 -F3 -i "$p" ;;
			*) patch -Np1 -i "$p" ;;
			esac
		done
	]],
		opts
	)
end

function build()
	-- DEFINES and make arguments from Debian, as Arch Linux uses them.
	-- -std=gnu17: UnZip predates C23, GCC's default since GCC 15.
	cmd(
		[[
		cd unzip60
		DEFINES='-DACORN_FTYPE_NFS -DWILD_STOP_AT_DIR -DLARGE_FILE_SUPPORT
			-DUNICODE_SUPPORT -DUNICODE_WCHAR -DUTF8_MAYBE_NATIVE -DNO_LCHMOD
			-DDATE_FORMAT=DF_YMD -DUSE_BZIP2 -DNOMEMCPY -DNO_WORKING_ISPRINT'
		# One line: a newline in CF would split the Makefile's compile command.
		DEFINES=$(echo $DEFINES)
		make -f unix/Makefile prefix=/usr \
			D_USE_BZ2=-DUSE_BZIP2 L_BZ2=-lbz2 \
			LF2="${LDFLAGS:-}" CF="${CFLAGS:-} ${CPPFLAGS:-} -I. $DEFINES -std=gnu17" \
			unzips
	]],
		opts
	)
end

function package()
	-- The Makefile installs the programs, zipgrep and the manual pages.
	cmd(
		[[
		cd unzip60
		make -f unix/Makefile prefix=stage/usr install
		install -Dm755 -t "$ROOT/usr/bin" stage/usr/bin/*
	]],
		opts
	)
	zman("unzip60/stage/usr/share/man/man1")
	zlicense("unzip60/LICENSE")
end

function test()
	-- files/test-bzip2.zip holds a.txt ("hello"), compressed with bzip2:
	-- an unzip built without bzip2 support lists it but cannot extract it.
	cmd(
		[[
		"$ROOT/usr/bin/unzip" -v | grep -q USE_BZIP2
		rm -rf unzip-test
		"$ROOT/usr/bin/unzip" -l "$PKGLUADIR/files/test-bzip2.zip" | grep -q ' a.txt$'
		"$ROOT/usr/bin/unzip" -q "$PKGLUADIR/files/test-bzip2.zip" -d unzip-test
		test "$(cat unzip-test/a.txt)" = hello
	]],
		opts
	)
	return true
end
