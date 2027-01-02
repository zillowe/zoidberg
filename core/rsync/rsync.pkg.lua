local version = ZOI.VERSION or "3.5.3"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 = "6a9aca1df3d2f140b3a7645a83ff11d9e5054016aa0c23824fa5e17f592a99c62c5de95857c945064d4671976c02f6934b7bd136c7eec6fc8ed99a8edbe25178"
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
	sources = {
		{
			url = "https://download.samba.org/pub/rsync/src/rsync-" .. version .. ".tar.gz",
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
					"zoi:@core/acl:dev",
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
			"zoi:@core/acl:libs",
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

service({
	units = {
		systemd = { "rsyncd.service" },
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- Arch Linux's backport (symlink permissions on systems without
	-- lchmod), and its rename of the daemon's units to rsyncd.
	cmd(
		[[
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
	-- Upstream's test suite, as Arch Linux's check() runs it (after making
	-- sure IPv6 support is in); then the staged rsync copies a tree locally,
	-- and after changes brings the copy back in line, deleting what went.
	cmd(
		[[
		cd "rsync-$VER"
		if ./rsync -V | grep -q 'no IPv6'; then
			echo "rsync built without IPv6 support" >&2
			exit 1
		fi
		make test
		cd ..
		R="$ROOT/usr/bin/rsync"
		"$R" --version | grep -qF "version $VER"
		"$R" --version | grep -qi xxhash
		test -f "$ROOT/usr/share/man/man1/rsync.1"
		w="$(mktemp -d "$PWD/rsync-test.XXXXXX")"
		mkdir -p "$w/src/sub"
		echo zoi > "$w/src/a"
		echo berg > "$w/src/sub/b"
		"$R" -a "$w/src/" "$w/dst/"
		diff -r "$w/src" "$w/dst"
		rm "$w/src/a"
		echo changed > "$w/src/sub/b"
		"$R" -a --delete "$w/src/" "$w/dst/"
		diff -r "$w/src" "$w/dst"
		test ! -e "$w/dst/a"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
