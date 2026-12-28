local version = ZOI.VERSION or "7.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
-- Upstream publishes the release tarball without a signature. The hash
-- matches Gentoo's Manifest and Alpine Linux's APKBUILD (sha512).
local sha512 = "f99dd1c8f547c3d06e5459ba072438192a49d76c569de7915994beb269645092522d8136a212999382f88ca1d29c50f6482306d47197dc0994d168bcd4141f26"

metadata({
	name = "testdisk",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Checks and undeletes partitions, plus PhotoRec, a signature based file recovery tool",
	long_description = "TestDisk brings back lost partitions and makes disks start again. PhotoRec recovers deleted pictures, documents and other files; QPhotoRec does so in a window.",
	screenshots = {
		{ url = "https://www.cgsecurity.org/mw/images/QPhotoRec_Screenshot.png", caption = "QPhotoRec: choosing the disk to recover files from" },
	},
	categories = { "system", "utilities" },
	website = "https://www.cgsecurity.org/wiki/TestDisk",
	git = "https://github.com/cgsecurity/testdisk",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christophe Grenier",
		website = "https://www.cgsecurity.org",
	},
	sub_packages = { "main", "qphotorec" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fidentify", "photorec", "testdisk" },
		qphotorec = { "qphotorec" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "testdisk", "photorec" },
			hints = { dnf = "testdisk", pacman = "testdisk" },
		},
		qphotorec = {
			commands = { "qphotorec" },
			hints = { dnf = "qphotorec" },
		},
	},
	tags = { "c", "cli", "storage", "recovery", "partition" },
	sources = {
		{
			url = "https://www.cgsecurity.org/testdisk-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/ntfs-3g:libs",
					"zoi:@core/pkgconf",
					"zoi:@core/progsreiserfs",
					"zoi:@core/util-linux",
					"zoi:@core/zlib",
					-- qphotorec (moc, rcc, lrelease)
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/tools",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/e2fsprogs",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/ncurses",
					"zoi:@core/ntfs-3g:libs",
					"zoi:@core/progsreiserfs",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
				},
			},
			qphotorec = {
				required = {
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/ntfs-3g:libs",
					"zoi:@core/progsreiserfs",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
					"zoi:@main/kde/qt5/base",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

-- qphotorec's files (Fedora's qphotorec sub-package).
local qphotorec_files = {
	"usr/bin/qphotorec",
	"usr/share/man/man8/qphotorec.8*",
	"usr/share/man/zh_CN/man8/qphotorec.8*",
	"usr/share/applications/qphotorec.desktop",
	"usr/share/icons",
}

function build()
	-- Options follow Arch Linux's PKGBUILD (NTFS through libntfs-3g, ext2/3/4
	-- through libext2fs, no libewf, sudo offered for unprivileged runs),
	-- with the optional libraries named explicitly, and libjpeg-turbo so
	-- PhotoRec checks the JPEG files it recovers by decoding them.
	-- Differences: qphotorec, the Qt front end, is built (Arch Linux has no
	-- Qt in the build; Fedora builds it, in its own qphotorec package, as
	-- here). Release 7.2's configure only knows Qt 5, so it uses
	-- main/kde/qt5/base. Also unlike Arch Linux, ReiserFS 3 is read through
	-- libreiserfs (@core/progsreiserfs, --with-reiserfs; Gentoo's reiserfs
	-- USE flag).
	once.run("built", function()
		cmd(
			[[
			cd "testdisk-$VER"
			./configure \
				--prefix=/usr \
				--with-ext2fs \
				--with-ncurses \
				--with-ntfs3g \
				--with-uuid \
				--with-zlib \
				--without-ewf \
				--with-jpeg \
				--without-ntfs \
				--with-reiserfs \
				--enable-qt \
				--enable-sudo \
				--with-sudo-bin=/usr/bin/sudo
			make
		]],
			opts
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	cmd([[make -C "testdisk-$VER" DESTDIR="$ROOT" install]], opts)
	if sub == "qphotorec" then
		files.keep(qphotorec_files)
	else
		files.remove(qphotorec_files)
	end

	zlicense("testdisk-" .. version .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "qphotorec" then
		-- The GUI needs a display: check that it is linked with Qt 5 and
		-- that its desktop entry and icons are there.
		cmd(
			[[
			test -x "$ROOT/usr/bin/qphotorec"
			readelf -d "$ROOT/usr/bin/qphotorec" | grep -q 'libQt5Widgets'
			test -f "$ROOT/usr/share/applications/qphotorec.desktop"
			test -f "$ROOT/usr/share/icons/hicolor/48x48/apps/qphotorec.png"
		]],
			opts
		)
		return true
	end
	cmd(
		[[
		"$ROOT/usr/bin/testdisk" /version | grep -F "Version: $VER"
		"$ROOT/usr/bin/photorec" /version | grep -F "Version: $VER"
		# The libraries it was built with ("none" for those left out).
		libs="$("$ROOT/usr/bin/testdisk" /version | grep -F 'ext2fs lib:')"
		echo "$libs"
		if echo "$libs" | grep -qE 'ext2fs lib: none|ntfs lib: none|reiserfs lib: none'; then
			echo "built without libext2fs, libntfs-3g or libreiserfs" >&2
			false
		fi
		if "$ROOT/usr/bin/photorec" /version | grep -qE 'libjpeg: none'; then
			echo "built without libjpeg" >&2
			false
		fi
		test -x "$ROOT/usr/bin/fidentify"
		test ! -e "$ROOT/usr/bin/qphotorec"
	]],
		opts
	)
	return true
end
