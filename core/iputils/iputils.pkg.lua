local version = ZOI.VERSION or "20250605"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
local sha512 =
	"1f3df2a4ea0a3f95bb9657d9ee36ed929fa841c9442dfd04e5d7f55ef533b0cac3182c2172b627c7ad7f366afdc1d232f2618d701bd1c601feadbfc754059cae"
-- Release signing key (Petr Vorel), matching Arch Linux's validpgpkeys.
local signing_key = "2016FEA4858B1C36B32E833AC0DEC2EE72F33A5F"

-- As Arch Linux builds it (arch-meson defaults: IDN and the manual pages).
-- ping needs no capability: systemd opens unprivileged ICMP sockets to
-- every group (net.ipv4.ping_group_range), as on Arch Linux.

metadata({
	name = "iputils",
	repo = "core",
	version = version,
	revision = "7",
	debug = { sub_package = true },
	description = "Network monitoring tools, including ping, arping, and tracepath",
	website = "https://github.com/iputils/iputils",
	license = "BSD-3-Clause AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Petr Vorel and others",
		website = "https://github.com/iputils/iputils",
	},
	bins = {
		"arping",
		"clockdiff",
		"ping",
		"tracepath",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ping" },
		hints = { dnf = "iputils", pacman = "iputils" },
	},
	tags = { "c", "cli", "networking" },
	sources = {
		{
			url = "https://github.com/iputils/iputils/releases/download/" .. version .. "/iputils-" .. version .. ".tar.xz",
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
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					-- translations (USE_GETTEXT, on by default)
					"zoi:@core/gettext",
					"zoi:@core/libcap",
					"zoi:@core/libidn2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libcap",
			"zoi:@core/libidn2",
		},
	},
})

local src = "iputils-" .. version

function build()
	-- The meson module's plain build type, as arch-meson (the recipe used
	-- meson's release type, whose -O3 replaced the registry's flags).
	meson.setup(src, "build", { "-DUSE_IDN=true", "-DBUILD_MANS=true" })
	meson.compile("build")
end

function package()
	meson.install("build")
	-- LICENSE maps each tool to its license; the texts are in Documentation/.
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/Documentation/LICENSE.BSD3")
	zlicense(src .. "/Documentation/LICENSE.GPL2")
end

function test()
	-- Sending packets needs ICMP sockets the build sandbox may not allow
	-- (Arch runs no tests); here, every staged tool reports its version
	-- and its IDN support, and the manual pages are there.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		for t in ping arping tracepath clockdiff; do
			"$ROOT/usr/bin/$t" -V | grep -qF "$VER"
		done
		"$ROOT/usr/bin/ping" -V | grep -q 'IDN: yes'
		"$ROOT/usr/bin/ping" -V | grep -q 'NLS: yes'
		test -f "$ROOT/usr/share/man/man8/ping.8"
	]],
		{ VER = version }
	)
	return true
end
