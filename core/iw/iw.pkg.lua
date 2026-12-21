local version = ZOI.VERSION or "6.17"
local sh = REQUIRE("sh")
local sha512 =
	"4c0d80d54e69dddc4c70469fad6a647199f98223835dd36dc174b82e425492779330a0fa3d7287190ccf02c597cb78c4bfa97b7c1f1e0a27335edb56c9f831d1"
-- Release signing key (Johannes Berg), as listed by Arch Linux; kernel.org
-- release tarballs are signed with its signing subkey.
local signing_key = "C0EBC440F6DA091C884D8532E0F373F37BF9099A"

-- As Arch Linux builds it. Upstream has no tests (Arch runs none).

metadata({
	name = "iw",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "nl80211 based CLI configuration utility for wireless devices",
	website = "https://wireless.wiki.kernel.org/en/users/documentation/iw",
	-- The COPYING file is the ISC license (Arch lists "GPL").
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Johannes Berg and the iw contributors",
		website = "https://git.kernel.org/pub/scm/linux/kernel/git/jberg/iw.git",
	},
	bins = { "iw" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "iw" },
		hints = { dnf = "iw", pacman = "iw" },
	},
	tags = { "c", "cli", "wireless", "networking" },
	sources = {
		-- The release tarball (Arch Linux builds the signed git tag; the
		-- tarball holds the same tree).
		-- kernel.org signs the uncompressed tar.
		{
			url = {
				"https://cdn.kernel.org/pub/software/network/iw/iw-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/software/network/iw/iw-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/software/network/iw/iw-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://cdn.kernel.org/pub/software/network/iw/iw-" .. version .. ".tar.sign",
				"https://www.kernel.org/pub/software/network/iw/iw-" .. version .. ".tar.sign",
				"https://mirrors.kernel.org/pub/software/network/iw/iw-" .. version .. ".tar.sign",
			},
			sig_decompressed = true,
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
					"zoi:@core/libnl",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libnl",
		},
	},
})

local src = "iw-" .. version

function build()
	-- As Arch Linux's PKGBUILD; iw's Makefile takes CFLAGS and LDFLAGS from
	-- the environment.
	sh.run([[make -C "$SRC" -j"$(nproc)"]], { SRC = src })
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" SBINDIR=/usr/bin install]], { SRC = src })
	zlicense(src .. "/COPYING")
end

function test()
	-- Wireless devices are not there in CI: the staged iw reports its
	-- version, knows its commands, and fails cleanly without nl80211 or a
	-- device; its manual page is there.
	sh.run(
		[[
		iw="$ROOT/usr/bin/iw"
		"$iw" --version | grep -qF "$VER"
		"$iw" help 2>&1 | grep -q 'dev <devname> scan'
		if "$iw" dev zoi-no-such-dev info >/dev/null 2>&1; then exit 1; fi
		ls "$ROOT"/usr/share/man/man8/iw.8* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
