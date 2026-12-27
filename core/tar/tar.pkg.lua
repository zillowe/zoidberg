local version = ZOI.VERSION or "1.35"
local sha512 = "8b84ed661e6c878fa33eb5c1808d20351e6f40551ac63f96014fb0d0b9c72d5d94d8865d39e36bcb184fd250f84778a3b271bbd8bd2ceb69eece0c3568577510"
-- Upstream signs releases (key 325F650C4C2B6AD58807327A3602B07F55D0C732, Sergey Poznyakoff),
-- but the key is only bound with SHA-1 self-signatures, which Zoi's
-- verifier rejects. The signature was checked with gpg when this hash was
-- recorded; the pinned hash is the trust anchor.

metadata({
	name = "tar",
	repo = "core",
	version = version,
	revision = "9",
	debug = { sub_package = true },
	description = "Utility used to store, backup, and transport files",
	website = "https://www.gnu.org/software/tar/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "tar" },
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		scripts = { "backup", "restore" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's tar stands in for this one.
	compat = {
		commands = { "tar" },
		hints = { dnf = "tar", apt = "tar", pacman = "tar", zypper = "tar" },
	},
	sub_packages = { "main", "scripts" },
	main_subs = { "main" },
	tags = { "c", "cli", "archive" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/tar/tar-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/tar/tar-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/tar/tar-" .. version .. ".tar.xz",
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
					"zoi:@core/acl:dev",
					"zoi:@core/attr:dev",
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/libselinux",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libselinux",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/acl:libs",
					"zoi:@core/glibc",
				},
			},
			scripts = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/tar",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "tar-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/fix-libacl-conflicts.patch"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "tar-$VER"
		export FORCE_UNSAFE_CONFIGURE=1
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--libexecdir=/usr/lib/tar \
			--with-selinux \
			--enable-backup-scripts
		make -j"$(nproc)" WERROR_CFLAGS=""
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" or sub == "" then
		cmd(
			[[
			make -C "tar-$VER" DESTDIR="$ROOT" install
			# The backup/restore scripts belong in tar:scripts.
			rm -f "$ROOT"/usr/bin/{backup,restore}
			rm -f "$ROOT"/usr/lib/tar/{backup.sh,dump-remind}
		]],
			opts
		)
		zlicense("tar-" .. version .. "/COPYING")
	elseif sub == "scripts" then
		cmd(
			[[
			cd "tar-$VER"
			install -Dm755 scripts/backup "$ROOT/usr/bin/backup"
			install -Dm755 scripts/restore "$ROOT/usr/bin/restore"
			install -Dm755 scripts/backup.sh "$ROOT/usr/lib/tar/backup.sh"
			install -Dm755 scripts/dump-remind "$ROOT/usr/lib/tar/dump-remind"
		]],
			opts
		)
		zlicense("tar-" .. version .. "/COPYING")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"

	-- Runs once for each sub-package, whose $ROOT holds only its own files:
	-- tar itself is not in that of the scripts.
	if sub == "scripts" then
		cmd(
			[[
			for s in bin/backup bin/restore lib/tar/backup.sh lib/tar/dump-remind; do
				test -x "$ROOT/usr/$s"
				bash -n "$ROOT/usr/$s"
			done
			test ! -e "$ROOT/usr/bin/tar"
		]],
			opts
		)
		return true
	end

	-- Upstream's test suite, as Arch Linux's check() runs it; then the
	-- staged tar archives a tree (a symlink included), plain and through
	-- gzip, lists it and restores it identically.
	cmd(
		[[
		make -C "tar-$VER" check
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		T="$ROOT/usr/bin/tar"
		"$T" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/tar-test.XXXXXX")"
		mkdir -p "$w/src/sub" "$w/out" "$w/outz"
		echo zoi > "$w/src/a"
		echo berg > "$w/src/sub/b"
		ln -s sub/b "$w/src/link"
		"$T" -C "$w/src" -cf "$w/t.tar" .
		"$T" -tf "$w/t.tar" | grep -qx './sub/b'
		"$T" -C "$w/out" -xf "$w/t.tar"
		diff -r "$w/src" "$w/out"
		test "$(readlink "$w/out/link")" = sub/b
		"$T" -C "$w/src" -czf "$w/t.tar.gz" .
		"$T" -C "$w/outz" -xzf "$w/t.tar.gz"
		diff -r "$w/src" "$w/outz"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
