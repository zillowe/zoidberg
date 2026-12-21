local version = ZOI.VERSION or "1.1.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums.
local sha512 =
	"d7a1d70a58b7d34ddd01a91d3ccbc086a36626b7081cfcbb150d24288c6adad612b042ba7ea63a218595afb2ee04384c0f8ba84ee3c6bd29913724b54e898d83"
-- Upstream signs the release with 4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E
-- (Alan Coopersmith's earlier key, listed by Arch Linux), but it is a DSA-1024
-- key bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's
-- standard policy) rejects; the pinned hash is the trust anchor.

-- As Arch Linux, plus the protocol specification (as Rocky Linux's
-- libXdmcp-devel): DocBook made into HTML and text with xmlto, the X.Org
-- style sheets (@core/xorg/xorg-sgml-doctools) and lynx (text); no PDF
-- (FOP is not packaged).
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libxdmcp",
	repo = "core/xorg",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "X11 Display Manager Control Protocol library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxdmcp",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxdmcp",
	license = "MIT-open-group",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libXdmcp.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libXdmcp.so.6" },
			hints = { dnf = "libXdmcp", pacman = "libxdmcp" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "xdmcp" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libXdmcp-" .. version .. ".tar.xz",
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
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xorgproto",
					-- the protocol specification
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/libxslt",
					"zoi:@core/lynx",
					"zoi:@core/xmlto",
					"zoi:@core/xorg/xorg-sgml-doctools",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libxdmcp",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libXdmcp-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--disable-static",
			"--enable-docs",
			"--with-xmlto",
			"--without-fop",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libXdmcp.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libXdmcp.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libXdmcp.so.6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/Xdmcp.h"
			grep -q 'X Display Manager Control Protocol' "$ROOT/usr/share/doc/libXdmcp/xdmcp.html"
			test -s "$ROOT/usr/share/doc/libXdmcp/xdmcp.txt"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xdmcp
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
