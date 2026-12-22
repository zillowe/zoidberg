local version = ZOI.VERSION or "1.4.5"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- The release tarball (Arch Linux builds GitHub's archive of the tag). The
-- hash matches Gentoo's Manifest (sys-fs/exfatprogs).
local sha512 =
	"4e38d109044eaf5ca9ed751648e5684363b6d9507060f61d24aa1b348ff2ea6fc98cc33fba14908821fbd6d99cd11de836dbafa662f4f22f8b78d40f919ef673"
-- Release signing key (Hyunchul Lee), the one Gentoo verifies with
-- (sec-keys/openpgp-keys-hclee). The copy is from keys.openpgp.org, whose
-- self-signature no longer expires (the 2021 expiry on other keyservers is
-- stale).
local signing_key = "D58529CC5376E36D6E1E6F6234F230FAF78E48D3"

-- As Arch Linux builds it, with every tool's manual page. Upstream's tests
-- need loop devices and root (Arch runs none). Rocky Linux (1.2.8) builds
-- it without patches.

metadata({
	name = "exfatprogs",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = "https://github.com/exfatprogs/exfatprogs/releases/download/" .. version .. "/exfatprogs-" .. version .. ".tar.xz",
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
local src = "exfatprogs-" .. version

function build()
	-- The release tarball ships configure, so Arch's ./autogen.sh (for the
	-- tag archive) is not needed.
	autotools.configure(src, { "--sbindir=/usr/bin", "--libexecdir=/usr/lib/exfatprogs" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- As Arch Linux: every tool's man page.
	sh.run([[cd "$SRC" && install -Dm644 -t "$ROOT/usr/share/man/man8" */*.8]], { SRC = src })
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged tools format, label, check, relabel and dump an exFAT
	-- image file, unprivileged.
	sh.run([[
		b="$ROOT/usr/bin"
		w="$(mktemp -d "$PWD/exfat-test.XXXXXX")"
		truncate -s 64M "$w/fs.img"
		"$b/mkfs.exfat" -L ZOITEST "$w/fs.img"
		"$b/fsck.exfat" -n "$w/fs.img"
		"$b/exfatlabel" "$w/fs.img" | grep -F ZOITEST
		"$b/exfatlabel" "$w/fs.img" RELABEL
		"$b/exfatlabel" "$w/fs.img" | grep -F RELABEL
		"$b/fsck.exfat" -n "$w/fs.img"
		"$b/dump.exfat" "$w/fs.img" | grep -qi 'volume'
		rm -rf "$w"
	]])
	return true
end
