local version = ZOI.VERSION or "1.1.10"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums (Arch Linux builds the signed git tag).
local sha512 =
	"5908e6a68cdf2af2078454086f408ccff82d08ca7b9a49213d7a1fd6fbd5682742bd000b354e961d1be0654ab73fd59707bdcb4f1b9e19743e2e8fd1b9806e71"
-- Upstream signs the release with 3C2C43D9447D5938EF4551EBE23B7E70B467F0BF
-- (Peter Hutterer, listed by Arch Linux for the git tag), but the key is only
-- bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's standard
-- policy) rejects; the pinned hash is the trust anchor.

-- As Arch Linux, from the release tarball instead of the git tag. The
-- encoding files themselves are @core/xorg/fonts-encodings.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- libraries, dev the headers, .so links, pkg-config files, API manual pages
-- and specifications.

metadata({
	name = "libfontenc",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 font encoding library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libfontenc",
	git = "https://gitlab.freedesktop.org/xorg/lib/libfontenc",
	license = "MIT",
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
		main = { "libfontenc.so" },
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
			libs = { "libfontenc.so.1" },
			hints = { dnf = "libfontenc", pacman = "libfontenc" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "font" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libfontenc-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/font-util",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/zlib",
				},
				-- Required by Arch Linux; optional here, as building the encodings
				-- needs mkfontscale, which links libfontenc.
				optional = {
					"zoi:@core/xorg/fonts-encodings:for the X.Org encoding files",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libfontenc",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
})

local src = "libfontenc-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--sysconfdir=/etc", "--localstatedir=/var", "--disable-static", "--with-encodingsdir=/usr/share/fonts/encodings" })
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
		files.keep({ "usr/lib/libfontenc.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libfontenc.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libfontenc.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/fonts/fontenc.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" fontenc
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
