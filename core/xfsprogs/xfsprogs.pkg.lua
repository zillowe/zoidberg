local version = ZOI.VERSION or "7.3.0"
local sha512 =
	"870bd21240d4b8d28dca57293061e6544c4261c0253b7cda66e56f55e052f08442574e0805abc49f3dc6b9a149d29e526bab0d7e1473e56ba5d47ed714a868f2"
-- Release signing key (Andrey Albershteyn), one of those Arch Linux lists.
local signing_key = "AE1B2A9562721A6FC4307C1F46A7EA18AC33E108"

metadata({
	name = "xfsprogs",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "XFS filesystem utilities",
	website = "https://xfs.wiki.kernel.org",
	git = "https://git.kernel.org/pub/scm/fs/xfs/xfsprogs-dev.git",
	license = "GPL-2.0-only AND LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The XFS developers",
		website = "https://xfs.wiki.kernel.org",
	},
	bins = {
		"fsck.xfs",
		"mkfs.xfs",
		"xfs_admin",
		"xfs_copy",
		"xfs_db",
		"xfs_estimate",
		"xfs_freeze",
		"xfs_fsr",
		"xfs_growfs",
		"xfs_info",
		"xfs_io",
		"xfs_logprint",
		"xfs_mdrestore",
		"xfs_metadump",
		"xfs_quota",
		"xfs_repair",
		"xfs_scrub",
		"xfs_spaceman",
	},
	provides = { "libhandle.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libhandle.so.1" },
		hints = { dnf = "xfsprogs", pacman = "xfsprogs" },
	},
	tags = { "c", "cli", "filesystem", "xfs" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/device-mapper",
					"zoi:@core/gcc",
					"zoi:@core/icu",
					"zoi:@core/libedit",
					"zoi:@core/libinih",
					"zoi:@core/liburcu",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/util-linux",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/device-mapper",
			"zoi:@core/libedit",
			"zoi:@core/libinih",
			"zoi:@core/liburcu",
			"zoi:@core/util-linux:libs",
		},
		-- As Arch Linux (python-dbus for xfs_scrub_all and an SMTP
		-- forwarder for xfs_scrub_fail are not in Zoidberg).
		optional = {
			"zoi:@core/icu:for xfs_scrub",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- The release tarball (Arch Linux builds the signed git tag; the
	-- tarball is the same release, signed by a key Arch Linux lists).
	cmd(
		[[
		fetch() {
			for base in \
				"https://cdn.kernel.org/pub/linux/utils/fs/xfs/xfsprogs" \
				"https://mirrors.edge.kernel.org/pub/linux/utils/fs/xfs/xfsprogs" \
				"https://www.kernel.org/pub/linux/utils/fs/xfs/xfsprogs"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "xfsprogs-$VER.tar.xz"
		fetch "xfsprogs-$VER.tar.sign"
		echo "$SHA512  xfsprogs-$VER.tar.xz" | sha512sum -c -
		# kernel.org signs the uncompressed tar.
		xz -dk "xfsprogs-$VER.tar.xz"
	]],
		opts
	)
	local tar = "xfsprogs-" .. version .. ".tar"
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tar, tar .. ".sign", key) then
		error("bad upstream signature on " .. tar .. ".xz")
	end
	cmd(
		[[
		tar -xf "xfsprogs-$VER.tar"
		rm -f "xfsprogs-$VER.tar"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "xfsprogs-$VER"
		make configure

		# As Arch Linux: xfs_scrub calls libicuuc directly, which the link
		# line otherwise lacks.
		sed -r -i 's/\$\(LIBICU_LIBS\)/\0 -licuuc/' scrub/Makefile

		# The build honours CFLAGS; an empty OPTIMIZER keeps upstream's
		# default flags from being added to them (kept when no CFLAGS are
		# set, so the build is still optimised).
		if [ -n "${CFLAGS:-}" ]; then
			export OPTIMIZER=" "
		fi
		./configure --prefix=/usr --sbindir=/usr/bin --libexecdir=/usr/lib \
			--with-systemd-unit-dir=/usr/lib/systemd/system \
			--localstatedir=/var --enable-editline
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "xfsprogs-$VER"
		make PKG_USER=root PKG_GROUP=root DIST_ROOT="$ROOT" \
			PKG_ROOT_SBIN_DIR="/usr/bin" install
		make PKG_USER=root PKG_GROUP=root DIST_ROOT="$ROOT" \
			PKG_ROOT_SBIN_DIR="/usr/bin" install-dev
	]],
		opts
	)

	local src = "xfsprogs-" .. version
	zlicense(src .. "/LICENSES/GPL-2.0")
	zlicense(src .. "/LICENSES/LGPL-2.1")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/mkfs.xfs" -V
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/xfs_repair" -V
	]],
		opts
	)
	return true
end
