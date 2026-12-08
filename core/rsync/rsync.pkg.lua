local version = ZOI.VERSION or "3.5.2"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 = "751bf76d759d101d2b3a8f800d7512df1973753e0438885e75d4bdbda842e9f2cf265616aaebd48a1a6740903444b29338e54c66c793c3f2c080eb08802f8c14"
-- Release signing key (Zen Dodd), an rsync maintainer; listed as a valid
-- key by Arch Linux. The release is signed with one of its subkeys.
local signing_key = "C0E1054505704F757D925AB26A64E8AA2EFBCF5D"

metadata({
	name = "rsync",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A fast and versatile file copying tool for remote and local files",
	website = "https://rsync.samba.org/",
	git = "https://github.com/RsyncProject/rsync",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The rsync developers",
		website = "https://rsync.samba.org/",
	},
	bins = { "rrsync", "rsync", "rsync-ssl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "rsync" },
		hints = { dnf = "rsync", pacman = "rsync" },
	},
	backup = { "${usrroot}/etc/rsyncd.conf" },
	tags = { "c", "cli", "sync", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/lz4",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/popt",
					"zoi:@core/python",
					"zoi:@core/xxhash",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl",
			"zoi:@core/glibc",
			"zoi:@core/lz4",
			"zoi:@core/openssl",
			"zoi:@core/popt",
			"zoi:@core/xxhash",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
		optional = {
			"zoi:@core/python:for rrsync",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "rsync-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://download.samba.org/pub/rsync/src"
		curl -sSfL --retry 3 --retry-all-errors "$base/rsync-$VER.tar.gz" -o "rsync-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/rsync-$VER.tar.gz.asc" -o "rsync-$VER.tar.gz.asc"
		echo "$SHA512  rsync-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- Arch Linux's backport (symlink permissions on systems without
	-- lchmod), and its rename of the daemon's units to rsyncd.
	cmd(
		[[
		tar -xf "rsync-$VER.tar.gz"
		cd "rsync-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-syscall-skip-unsupported-symlink-chmod.patch"
		sed -i '/^Conflicts=/s|rsync.service|rsyncd.service|' packaging/systemd/rsync.socket
	]],
		opts
	)
end

function build()
	-- The release ships its man pages, so they are not rebuilt.
	cmd(
		[[
		cd "rsync-$VER"
		./configure \
			--prefix=/usr \
			--enable-ipv6 \
			--disable-debug \
			--with-rrsync \
			--with-included-popt=no \
			--with-included-zlib=no
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "rsync-$VER"
		make DESTDIR="$ROOT" install
		for i in support/*; do
			install -D -m644 "$i" "$ROOT/usr/share/doc/rsync/$i"
		done
		install -D -m644 tech_report.tex "$ROOT/usr/share/doc/rsync/tech_report.tex"
		install -D -m644 "$PKGLUADIR/files/rsyncd.conf" "$ROOT/etc/rsyncd.conf"
		units="$ROOT/usr/lib/systemd/system"
		install -D -m644 packaging/systemd/rsync.service "$units/rsyncd.service"
		install -D -m644 packaging/systemd/rsync.socket "$units/rsyncd.socket"
		install -D -m644 packaging/systemd/rsync@.service "$units/rsyncd@.service"
	]],
		opts
	)
	zlicense("rsync-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/rsync" --version | grep -F "version $VER"
		"$ROOT/usr/bin/rsync" --version | grep -Fi "xxhash"
		test -f "$ROOT/usr/share/man/man1/rsync.1"
	]],
		opts
	)
	return true
end
