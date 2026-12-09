local version = ZOI.VERSION or "1.4.5"
-- The release tarball (Arch Linux builds GitHub's archive of the tag). The
-- hash matches Gentoo's Manifest (sys-fs/exfatprogs).
local sha512 = "4e38d109044eaf5ca9ed751648e5684363b6d9507060f61d24aa1b348ff2ea6fc98cc33fba14908821fbd6d99cd11de836dbafa662f4f22f8b78d40f919ef673"
-- Release signing key (Hyunchul Lee), the one Gentoo verifies with
-- (sec-keys/openpgp-keys-hclee). The copy is from keys.openpgp.org, whose
-- self-signature no longer expires (the 2021 expiry on other keyservers is
-- stale).
local signing_key = "D58529CC5376E36D6E1E6F6234F230FAF78E48D3"

metadata({
	name = "exfatprogs",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "exFAT filesystem userspace utilities for the Linux Kernel exfat driver",
	website = "https://github.com/exfatprogs/exfatprogs",
	git = "https://github.com/exfatprogs/exfatprogs",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Namjae Jeon, Hyunchul Lee and the exfatprogs contributors",
		website = "https://github.com/exfatprogs/exfatprogs",
	},
	bins = {
		"chdosattr",
		"dump.exfat",
		"exfat2img",
		"exfatlabel",
		"fsck.exfat",
		"lsdosattr",
		"mkfs.exfat",
		"tune.exfat",
	},
	-- As Arch Linux: it replaces the FUSE-era exfat-utils.
	provides = { "exfat-utils" },
	conflicts = { "exfat-utils" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "mkfs.exfat" },
		hints = { dnf = "exfatprogs", pacman = "exfatprogs" },
	},
	tags = { "c", "cli", "filesystem", "exfat" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "exfatprogs-" .. version .. ".tar.xz"
	cmd(
		[[
		base="https://github.com/exfatprogs/exfatprogs/releases/download/$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/exfatprogs-$VER.tar.xz" -o "exfatprogs-$VER.tar.xz"
		curl -sSfL --retry 3 --retry-all-errors "$base/exfatprogs-$VER.tar.xz.asc" -o "exfatprogs-$VER.tar.xz.asc"
		echo "$SHA512  exfatprogs-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "exfatprogs-$VER.tar.xz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD. The release tarball ships
	-- configure, so Arch's ./autogen.sh (for the tag archive) is not needed.
	cmd(
		[[
		cd "exfatprogs-$VER"
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--libexecdir=/usr/lib/exfatprogs
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "exfatprogs-$VER"
		make DESTDIR="$ROOT" install
		# As Arch Linux: every tool's man page.
		install -Dm644 -t "$ROOT/usr/share/man/man8" */*.8
	]],
		opts
	)

	zlicense("exfatprogs-" .. version .. "/COPYING")
end

function test()
	-- Upstream's tests (tests/) need loop devices and root; this formats,
	-- labels and checks an image file.
	cmd(
		[[
		truncate -s 64M exfat-test.img
		"$ROOT/usr/bin/mkfs.exfat" -L ZOITEST exfat-test.img
		"$ROOT/usr/bin/fsck.exfat" -n exfat-test.img
		"$ROOT/usr/bin/exfatlabel" exfat-test.img | grep -F ZOITEST
		rm -f exfat-test.img
	]],
		opts
	)
	return true
end
