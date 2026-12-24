local version = ZOI.VERSION or "3.0.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for GitHub's archive of
-- the release tag. Upstream publishes no signature.
local sha512 =
	"98d7d65085530e0e1d3e25218608867f1e8d978fc759777efe2e6034baa31db10f1dda46ef8e00ec6f3c23b91aea839da076bfa4fcb75d98111a08513f45506d"

-- As Arch Linux builds it (autotools, x86 SIMD on x86-64, shared only).
-- Upstream's unit tests need its GoogleTest submodule, which the archive
-- does not have, so they are not built. core/ffmpeg links it
-- (--enable-libzimg).

metadata({
	name = "zimg",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Scaling, colourspace conversion and dithering library",
	website = "https://github.com/sekrit-twc/zimg",
	git = "https://github.com/sekrit-twc/zimg",
	license = "WTFPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "sekrit-twc",
		website = "https://github.com/sekrit-twc/zimg",
	},
	-- main: libzimg.so.2
	-- dev: the headers, libzimg.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libzimg.so" },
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
			libs = { "libzimg.so.2" },
			hints = { dnf = "zimg", pacman = "zimg", apt = "libzimg2" },
		},
	},
	tags = { "c++", "library", "video", "image", "scaling" },
	sources = {
		{
			url = "https://github.com/sekrit-twc/zimg/archive/release-" .. version .. ".tar.gz",
			name = "zimg-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/zimg",
				},
			},
		},
	},
})

local src = "zimg-release-" .. version

function build()
	once.run("built", function()
		local flags = { "--disable-static" }
		-- The x86 SIMD kernels (SSE to AVX-512, chosen at run time).
		if SYSTEM.ARCH == "amd64" then
			table.insert(flags, "--enable-x86simd")
		end
		sh.run([[cd "$SRC" && ./autogen.sh]], { SRC = src })
		autotools.configure(src, flags)
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives or example sources.
	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/share/doc" })
	if sub == "main" then
		files.keep({ "usr/lib/libzimg.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libzimg.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libzimg.so.2" | grep -q 'SONAME.*libzimg.so.2'
			readelf -Ws --dyn-syms "$ROOT/usr/lib/libzimg.so.2" | grep -q ' zimg_filter_graph_build$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/zimg.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion zimg)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
