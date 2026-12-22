local version = ZOI.VERSION or "1.17.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"34c3795e5a48a66d89b72ee1777fb0bede489d5ec07018e6c9ef3c13bdd60b0358fc2c04a1f0ed0acb5b681aeeb92033db579036e4f5edd967fe56714c03acdf"
-- Matt Turner, who signed this release (listed by Arch Linux).
local signing_keys = {
	"3BB639E56F861FA2E86505690FDD682D974CA72A",
}

-- As Arch Linux: the XML descriptions of the X protocol and the xcbgen Python
-- module that libxcb (and xcb-util-*) generate their C bindings with.
-- Upstream's check validates the XML against its schema with xmllint.

metadata({
	name = "xcb-proto",
	repo = "core/xorg",
	version = version,
	revision = "1",
	description = "XML-XCB protocol descriptions",
	website = "https://xcb.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/xorg/proto/xcbproto",
	license = "X11-distribute-modifications-variant",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The XCB project",
		website = "https://xcb.freedesktop.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "x11", "xorg", "xcb", "protocol", "python" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/archive/individual/proto/xcb-proto-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- xmllint, for upstream's check
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			-- xcbgen is a Python module.
			"zoi:@core/python",
		},
	},
})

local src = "xcb-proto-" .. version

function build()
	autotools.configure(src, {})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's check, then the staged module imports and the pkg-config
	-- file points at the staged XML.
	sh.run(
		[[
		make -C "$SRC" check
		test -f "$ROOT/usr/share/xcb/xproto.xml"
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion xcb-proto)" = "$VER"
		PYTHONPATH="$(echo "$ROOT"/usr/lib/python3*/site-packages)" python3 -c '
from collections import defaultdict
# What the generator that uses xcbgen defines.
output = defaultdict(lambda: None)
import xcbgen.xtypes, xcbgen.state'
	]],
		{ SRC = src, VER = version }
	)
	return true
end
