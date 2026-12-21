local version = ZOI.VERSION or "7.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"0962786475bb18da5e24315457ace8fe9caa9fb8957c78a10348e1f8411ca7eb910301732dcd31641ef1d3ff1edd42a114700b713fea4bb53888bb77fd8146ff"
-- Release signing key (Michal Kubecek), one of those Arch Linux lists;
-- releases are signed by its subkey 58DDE3DDB89E566A76EA628EE77F2C1BF2D17695.
-- The copy committed here is the one in kernel.org's pgpkeys repository.
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD (sha512).
local signing_key = "D2CB120AB45957B721CD9596F4554567B91DE934"

-- As Arch Linux and Rocky Linux build it (netlink through libmnl), with
-- upstream's checks.

metadata({
	name = "ethtool",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		-- The release tarball (Arch Linux builds the signed git tag; the
		-- tarball holds the same tree with a generated configure).
		-- kernel.org signs the uncompressed tar.
		{
			url = {
				"https://cdn.kernel.org/pub/software/network/ethtool/ethtool-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/software/network/ethtool/ethtool-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/software/network/ethtool/ethtool-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://cdn.kernel.org/pub/software/network/ethtool/ethtool-" .. version .. ".tar.sign",
				"https://www.kernel.org/pub/software/network/ethtool/ethtool-" .. version .. ".tar.sign",
				"https://mirrors.kernel.org/pub/software/network/ethtool/ethtool-" .. version .. ".tar.sign",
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

local src = "ethtool-" .. version

function build()
	autotools.configure(src, { "--mandir=/usr/share/man", "--sbindir=/usr/bin" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/NEWS")
end

function test()
	-- Upstream's checks, as Arch Linux and Rocky Linux run them (decoding
	-- of register dumps and option parsing against canned data); then the
	-- staged ethtool reads the loopback interface's features, which needs
	-- no privileges.
	autotools.check(src)
	sh.run(
		[[
		e="$ROOT/usr/bin/ethtool"
		"$e" --version | grep -qF "$VER"
		"$e" -k lo | grep -q '^Features for lo:'
		test -f "$ROOT/usr/share/bash-completion/completions/ethtool"
	]],
		{ VER = version }
	)
	return true
end
