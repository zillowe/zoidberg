local version = ZOI.VERSION or "7.2"
local sha512 = "0962786475bb18da5e24315457ace8fe9caa9fb8957c78a10348e1f8411ca7eb910301732dcd31641ef1d3ff1edd42a114700b713fea4bb53888bb77fd8146ff"
-- Release signing key (Michal Kubecek), one of those Arch Linux lists;
-- releases are signed by its subkey 58DDE3DDB89E566A76EA628EE77F2C1BF2D17695.
-- The copy committed here is the one in kernel.org's pgpkeys repository.
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD (sha512).
local signing_key = "D2CB120AB45957B721CD9596F4554567B91DE934"

metadata({
	name = "ethtool",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utility for controlling network drivers and hardware",
	website = "https://www.kernel.org/pub/software/network/ethtool/",
	git = "https://git.kernel.org/pub/scm/network/ethtool/ethtool.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michal Kubecek and the ethtool contributors",
		website = "https://git.kernel.org/pub/scm/network/ethtool/ethtool.git",
	},
	bins = { "ethtool" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ethtool" },
		hints = { dnf = "ethtool", pacman = "ethtool" },
	},
	tags = { "c", "cli", "networking", "hardware" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libmnl",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libmnl",
		},
		optional = {
			"zoi:@core/bash-completion: bash completion support",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "ethtool-" .. version .. ".tar.xz"
	-- The release tarball (Arch Linux builds the signed git tag; the
	-- tarball holds the same tree with a generated configure).
	cmd(
		[[
		fetch() {
			for base in \
				"https://cdn.kernel.org/pub/software/network/ethtool" \
				"https://www.kernel.org/pub/software/network/ethtool" \
				"https://mirrors.kernel.org/pub/software/network/ethtool"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "ethtool-$VER.tar.xz"
		fetch "ethtool-$VER.tar.sign"
		echo "$SHA512  ethtool-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	-- kernel.org signs the uncompressed tar.
	cmd([[xz -dk "ethtool-$VER.tar.xz"]], opts)
	local tar = tarball:gsub("%.xz$", "")
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tar, tar .. ".sign", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "ethtool-$VER.tar.xz"]], opts)
end

function build()
	-- As Arch Linux's PKGBUILD, with its check().
	cmd(
		[[
		cd "ethtool-$VER"
		./configure \
			--prefix=/usr \
			--mandir=/usr/share/man \
			--sbindir=/usr/bin
		make
		make check
	]],
		opts
	)
end

function package()
	cmd([[make -C "ethtool-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("ethtool-" .. version .. "/COPYING")
	zdoc("ethtool-" .. version .. "/NEWS")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/ethtool" --version
		"$ROOT/usr/bin/ethtool" --version | grep -qF "$VER"
	]],
		opts
	)
	return true
end
