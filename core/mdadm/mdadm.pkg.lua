local version = ZOI.VERSION or "4.6"
local sha512 =
	"d11eefdffedefecea0786f7ec034305339b7d93d75916eb9501726de0a296dc668c8d0091d1c130805a5d47122ad6d944e46bd723430c15414a360c35d8b06be"
-- kernel.org publishes no signed tarball of mdadm 4.6 (Arch Linux builds
-- the signed git tag); this is git.kernel.org's snapshot of the mdadm-4.6
-- tag, pinned by hash. The hash matches Gentoo's Manifest and Alpine
-- Linux's APKBUILD (sha512).

metadata({
	name = "mdadm",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A tool for managing/monitoring Linux md device arrays, also known as Software RAID",
	website = "https://git.kernel.org/pub/scm/utils/mdadm",
	git = "https://git.kernel.org/pub/scm/utils/mdadm/mdadm.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Neil Brown and the mdadm contributors",
		website = "https://git.kernel.org/pub/scm/utils/mdadm",
	},
	bins = { "mdadm", "mdmon", "raid6check" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mdadm" },
		hints = { dnf = "mdadm", pacman = "mdadm" },
	},
	backup = {
		"${usrroot}/etc/mdadm.conf",
	},
	tags = { "c", "cli", "storage", "raid" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- The man pages are formatted with man.
					"zoi:@core/man-db",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/systemd",
		},
		optional = {
			"zoi:@core/bash:for the mdcheck script",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://git.kernel.org/pub/scm/utils/mdadm/mdadm.git/snapshot/mdadm-$VER.tar.gz" \
			-o "mdadm-$VER.tar.gz"
		echo "$SHA512  mdadm-$VER.tar.gz" | sha512sum -c -
		tar -xf "mdadm-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux. CXFLAGS replaces upstream's optimisation flags, so it
	-- falls back to upstream's -O2 when the environment sets no CFLAGS.
	cmd(
		[[
		cd "mdadm-$VER"
		make CXFLAGS="${CFLAGS:--O2}" BINDIR=/usr/bin UDEVDIR=/usr/lib/udev everything
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "mdadm-$VER"
		make INSTALL=/usr/bin/install BINDIR=/usr/bin DESTDIR="$ROOT" UDEVDIR=/usr/lib/udev install
		make SYSTEMD_DIR=/usr/lib/systemd/system BINDIR=/usr/bin DESTDIR="$ROOT" install-systemd
		install -Dm644 "$PKGLUADIR/files/mdadm.conf" "$ROOT/etc/mdadm.conf"

		install -Dm644 raid6check.8 "$ROOT/usr/share/man/man8/raid6check.8"
		install -Dm755 raid6check "$ROOT/usr/bin/raid6check"
	]],
		opts
	)

	local src = "mdadm-" .. version
	zdoc(src .. "/README.md")
	zlicense(src .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/mdadm" --version]], opts)
	return true
end
