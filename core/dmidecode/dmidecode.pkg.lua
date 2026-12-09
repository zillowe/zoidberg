local version = ZOI.VERSION or "3.7"
-- The hash matches Gentoo's Manifest (sha512).
local sha512 = "faa8f5975340241b4c4a6ae4b538bf7f88f55b2ab0e97ffeaae9a3a20c40fbf95e8310f69d06963f9fb34c7715e55ecfda039e1391a7a27a0be463ac3a1cc8fb"
-- Release signing key (Jean Delvare), the one Arch Linux lists; taken from
-- the kernel.org pgpkeys repository.
local signing_key = "7CA69F4460F1BDC41FD2C858A5526B9BB3CD4E6A"

metadata({
	name = "dmidecode",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Desktop Management Interface table related utilities",
	website = "https://www.nongnu.org/dmidecode/",
	git = "https://git.savannah.nongnu.org/git/dmidecode.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alan Cox, Jean Delvare and the dmidecode contributors",
		website = "https://www.nongnu.org/dmidecode/",
	},
	bins = {
		"biosdecode",
		"dmidecode",
		"ownership",
		"vpddecode",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "dmidecode" },
		hints = { dnf = "dmidecode", pacman = "dmidecode" },
	},
	tags = { "c", "cli", "hardware", "smbios" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/xz",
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
	local tarball = "dmidecode-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://download.savannah.gnu.org/releases/dmidecode" \
				"https://download-mirror.savannah.gnu.org/releases/dmidecode"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "dmidecode-$VER.tar.xz"
		fetch "dmidecode-$VER.tar.xz.sig"
		echo "$SHA512  dmidecode-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "dmidecode-$VER.tar.xz"]], opts)
end

function build()
	-- As Arch Linux's PKGBUILD (which edits sbin to bin in the Makefile;
	-- sbindir is set on the command line here instead).
	cmd([[make -C "dmidecode-$VER" prefix=/usr sbindir=/usr/bin]], opts)
end

function package()
	cmd(
		[[
		make -C "dmidecode-$VER" prefix=/usr sbindir=/usr/bin DESTDIR="$ROOT" install
		test ! -e "$ROOT/usr/sbin"
	]],
		opts
	)

	zlicense("dmidecode-" .. version .. "/LICENSE")
end

function test()
	-- Decoding needs the firmware tables (root); --version does not.
	cmd(
		[[
		"$ROOT/usr/bin/dmidecode" --version | grep -qxF "$VER"
		"$ROOT/usr/bin/biosdecode" --version
		"$ROOT/usr/bin/vpddecode" --version
		"$ROOT/usr/bin/ownership" --version
	]],
		opts
	)
	return true
end
