local version = ZOI.VERSION or "3.7"
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest (sha512).
local sha512 =
	"faa8f5975340241b4c4a6ae4b538bf7f88f55b2ab0e97ffeaae9a3a20c40fbf95e8310f69d06963f9fb34c7715e55ecfda039e1391a7a27a0be463ac3a1cc8fb"

-- As Arch Linux builds it: the programs in /usr/bin. Upstream has no test
-- suite. Rocky Linux's patches are backports to 3.6, upstream in 3.7.

metadata({
	name = "dmidecode",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		-- The pinned sha512 vouches for the tarball: upstream's signing key is
		-- bound with SHA-1, which Zoi's OpenPGP policy rejects.
		{
			url = {
				"https://download.savannah.gnu.org/releases/dmidecode/dmidecode-" .. version .. ".tar.xz",
				"https://download-mirror.savannah.gnu.org/releases/dmidecode/dmidecode-" .. version .. ".tar.xz",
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

local src = "dmidecode-" .. version

function build()
	-- As Arch Linux (which edits sbin to bin in the Makefile; sbindir is
	-- set on the command line here instead). The Makefile takes the
	-- build's CFLAGS and LDFLAGS from the environment.
	sh.run([[make -C "$SRC" -j"$(nproc)" prefix=/usr sbindir=/usr/bin]], { SRC = src })
end

function package()
	sh.run(
		[[
		make -C "$SRC" prefix=/usr sbindir=/usr/bin DESTDIR="$ROOT" install
		test ! -e "$ROOT/usr/sbin"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Decoding needs the firmware tables (root); the programs' versions
	-- and dmidecode's type keywords do not.
	sh.run(
		[[
		b="$ROOT/usr/bin"
		"$b/dmidecode" --version | grep -qxF "$VER"
		"$b/biosdecode" --version
		"$b/vpddecode" --version
		"$b/ownership" --version
		"$b/dmidecode" --type 2>&1 | grep -qw baseboard
		test -f "$ROOT/usr/share/man/man8/dmidecode.8"
	]],
		{ VER = version }
	)
	return true
end
