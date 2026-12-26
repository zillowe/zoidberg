local version = ZOI.VERSION or "0.14.5"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file, Alpine
-- Linux's APKBUILD and Gentoo's Manifest (sha512). Arch Linux builds GitLab's
-- archive of the tag; upstream signs neither.
local sha512 =
	"45bec8b427f3ae8df62e946eb21d3d31deed5e404d58cb9cd143669a2abb94d9ceb8add4f28b483a9c4215a8edba25be9308b6d3b63ad1ddc21653e0ab068dbc"

-- The SPICE protocol headers (enums, structures and the QXL and vd_agent
-- definitions) with their pkg-config file, as Arch Linux builds
-- spice-protocol. spice-gtk builds against them.

local sources = {
	{
		url = "https://www.spice-space.org/download/releases/spice-protocol-" .. version .. ".tar.xz",
		sha512 = sha512,
	},
}

metadata({
	name = "protocol",
	repo = "main/spice",
	version = version,
	revision = "1",
	description = "Headers for SPICE protocol",
	website = "https://www.spice-space.org/",
	git = "https://gitlab.freedesktop.org/spice/spice-protocol",
	license = "BSD-3-Clause AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Red Hat and the SPICE contributors",
		website = "https://gitlab.freedesktop.org/spice/spice-protocol",
	},
	bins = {},
	replaces = { "@main/spice-protocol<=0.14.5" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "spice-protocol", pacman = "spice-protocol", apt = "libspice-protocol-dev" },
	},
	tags = { "c", "headers", "spice", "remote-desktop" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
})

local src = "spice-protocol-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[[
		test -f "$ROOT/usr/include/spice-1/spice/protocol.h"
		test -f "$ROOT/usr/include/spice-1/spice/vd_agent.h"
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion spice-protocol)" = "$VER"
		printf '#include <spice/protocol.h>\n#include <spice/vd_agent.h>\nint main(void) { return SPICE_MAGIC == 0; }\n' > sp-test.c
		cc -I"$ROOT/usr/include/spice-1" sp-test.c -o sp-test
		./sp-test
	]],
		{ VER = version }
	)
	return true
end
