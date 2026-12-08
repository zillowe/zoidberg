local version = ZOI.VERSION or "6.17"
local sha512 = "4c0d80d54e69dddc4c70469fad6a647199f98223835dd36dc174b82e425492779330a0fa3d7287190ccf02c597cb78c4bfa97b7c1f1e0a27335edb56c9f831d1"
-- Release signing key (Johannes Berg), as listed by Arch Linux; kernel.org
-- release tarballs are signed with its signing subkey.
local signing_key = "C0EBC440F6DA091C884D8532E0F373F37BF9099A"

metadata({
	name = "iw",
	repo = "core",
	version = version,
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "iw-" .. version .. ".tar.xz"
	-- The release tarball (Arch Linux builds the signed git tag; the
	-- tarball holds the same tree).
	cmd(
		[[
		fetch() {
			for base in \
				"https://cdn.kernel.org/pub/software/network/iw" \
				"https://www.kernel.org/pub/software/network/iw" \
				"https://mirrors.kernel.org/pub/software/network/iw"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "iw-$VER.tar.xz"
		fetch "iw-$VER.tar.sign"
		echo "$SHA512  iw-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	-- kernel.org signs the uncompressed tar.
	cmd([[xz -dk "iw-$VER.tar.xz"]], opts)
	local tar = tarball:gsub("%.xz$", "")
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tar, tar .. ".sign", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "iw-$VER.tar.xz"]], opts)
end

function build()
	-- As Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "iw-$VER"
		make
	]],
		opts
	)
end

function package()
	cmd([[make -C "iw-$VER" DESTDIR="$ROOT" SBINDIR=/usr/bin install]], opts)

	zlicense("iw-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/iw" --version]], opts)
	return true
end
