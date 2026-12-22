local version = ZOI.VERSION or "1.2.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums.
local sha512 =
	"e544a1dc49a03390f76af35837bfd01f749b806d88d3ee806f20311c47ff53d0aeea4744feb875958031b17d50b57a89dcc41d81241c09333c88b268c44653a7"
-- Upstream signs the release with 4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E
-- (Alan Coopersmith's earlier key, listed by Arch Linux), but it is a DSA-1024
-- key bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's
-- standard policy) rejects; the pinned hash is the trust anchor.

-- As Arch Linux, with libuuid (@core/util-linux) for client IDs.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libsm",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 Session Management library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libsm",
	git = "https://gitlab.freedesktop.org/xorg/lib/libsm",
	license = "MIT AND MIT-open-group",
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
		main = { "libSM.so" },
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
			libs = { "libSM.so.6" },
			hints = { dnf = "libSM", pacman = "libsm" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "session" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libSM-" .. version .. ".tar.xz",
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
					"zoi:@core/util-linux",
					"zoi:@core/xorg/libice:dev",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/xorg/xtrans",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/util-linux:libs",
					"zoi:@core/xorg/libice",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libice:dev",
					"zoi:@core/xorg/libsm",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libSM-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--sysconfdir=/etc", "--disable-static" })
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
		files.keep({ "usr/lib/libSM.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libSM.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libSM.so.6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/SM/SMlib.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" sm
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
