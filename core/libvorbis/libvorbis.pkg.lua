local version = ZOI.VERSION or "1.3.7"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest. Upstream publishes no signature.
local sha512 =
	"bbf5f11f623d959b3ba98d6b52806521b0b918b59b867f0658c153ea1013293364eead4987e9e71f8798021379310860a2e548fcf89d10caf23d45e41aba45cd"

-- As Rocky Linux's libvorbis and libvorbis-devel (with its documentation).

metadata({
	name = "libvorbis",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Vorbis audio codec library",
	website = "https://www.xiph.org/vorbis/",
	git = "https://gitlab.xiph.org/xiph/vorbis",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Xiph.Org Foundation",
		website = "https://www.xiph.org/",
	},
	-- main: libvorbis, libvorbisenc and libvorbisfile
	-- dev: their headers, .so links, pkg-config files, vorbis.m4 and
	-- documentation
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libvorbis.so", "libvorbisenc.so", "libvorbisfile.so" },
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
			libs = { "libvorbis.so.0", "libvorbisenc.so.2", "libvorbisfile.so.3" },
			hints = { dnf = "libvorbis", pacman = "libvorbis", apt = "libvorbis0a" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"codec",
		"xiph",
	},
	sources = {
		{
			url = "https://downloads.xiph.org/releases/vorbis/libvorbis-" .. version .. ".tar.xz",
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
					"zoi:@core/libogg:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libogg",
				},
			},
			dev = {
				required = {
					"zoi:@core/libogg:dev",
					"zoi:@core/libvorbis",
				},
			},
		},
	},
})

local src = "libvorbis-" .. version

function build()
	once.run("built", function()
		-- As Rocky Linux: without -ffast-math, which breaks the codec's
		-- floating point on newer compilers.
		sh.run([[sed -i "s/-ffast-math//" "$SRC/configure"]], { SRC = src })
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libvorbis*.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libvorbis*.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/$SRC/lib/.libs" make -C "$SRC" -j1 check
			test -e "$ROOT/usr/lib/libvorbis.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/vorbis/codec.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" vorbis vorbisenc vorbisfile
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
