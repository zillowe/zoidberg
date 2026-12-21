local version = ZOI.VERSION or "1.3.7"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's release
-- tarball, which is not signed.
local sha512 =
	"e2b22e7a7e103af7adcc999d95484f991a0a33df02b912fe042b2e23d2af07381c737d23158dbf0fad770ee680572f86fbe04ab2ef33c81e2e0180ead2acc8ed"

-- As Arch Linux builds it: configure regenerated, C17 (the code predates
-- C23), NASM for the x86 assembly. The static library is dropped.
-- core/ffmpeg links it (--enable-libxvid).

metadata({
	name = "xvidcore",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Xvid MPEG-4 Part 2 video codec library",
	website = "https://www.xvid.com/",
	git = "https://svn.xvid.org/trunk/xvidcore",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Xvid team",
		website = "https://www.xvid.com/",
	},
	-- main: libxvidcore.so.4
	-- dev: the header and libxvidcore.so
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libxvidcore.so" },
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
			libs = { "libxvidcore.so.4" },
			hints = { pacman = "xvidcore", apt = "libxvidcore4" },
		},
	},
	tags = { "c", "library", "video", "codec", "mpeg4" },
	sources = {
		{
			url = "https://downloads.xvid.com/downloads/xvidcore-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/nasm",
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
					"zoi:@core/xvidcore",
				},
			},
		},
	},
})

local src = "xvidcore"

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC/build/generic"
			autoreconf -fiv
			export CFLAGS="${CFLAGS:-} -std=gnu17"
			./configure --prefix=/usr
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	sh.run([[make -C "$SRC/build/generic" DESTDIR="$ROOT" install]], { SRC = src })
	files.remove({ "usr/lib/libxvidcore.a" })
	if sub == "main" then
		files.keep({ "usr/lib/libxvidcore.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libxvidcore.so" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library's soname, and that it exports the API.
		main = [[
			readelf -d "$ROOT"/usr/lib/libxvidcore.so.4.* | grep -q 'SONAME.*libxvidcore.so.4'
			readelf -Ws --dyn-syms "$ROOT"/usr/lib/libxvidcore.so.4.* | grep -q ' xvid_encore$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/xvid.h"
			test -L "$ROOT/usr/lib/libxvidcore.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
