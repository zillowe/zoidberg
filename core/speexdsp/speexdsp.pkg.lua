local version = ZOI.VERSION or "1.2.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest. Upstream publishes no signature.
local sha512 =
	"41b5f37b48db5cb8c5a0f6437a4a8266d2627a5b7c1088de8549fe0bf0bb3105b7df8024fe207eef194096e0726ea73e2b53e0a4293d8db8e133baa0f8a3bad3"

-- As Rocky Linux's speexdsp and speexdsp-devel.

metadata({
	name = "speexdsp",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "DSP library derived from Speex: resampler, echo canceller, preprocessor and jitter buffer",
	website = "https://www.speex.org/",
	git = "https://gitlab.xiph.org/xiph/speexdsp",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jean-Marc Valin and the Xiph.Org Foundation",
		website = "https://www.speex.org/",
	},
	-- main: libspeexdsp.so.1
	-- dev: its headers, libspeexdsp.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libspeexdsp.so" },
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
			libs = { "libspeexdsp.so.1" },
			hints = { dnf = "speexdsp", pacman = "speexdsp", apt = "libspeexdsp1" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"dsp",
		"xiph",
	},
	sources = {
		{
			url = "https://downloads.xiph.org/releases/speex/speexdsp-" .. version .. ".tar.gz",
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
					"zoi:@core/speexdsp",
				},
			},
		},
	},
})

local src = "speexdsp-" .. version

function build()
	once.run("built", function()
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
		files.keep({ "usr/lib/libspeexdsp.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libspeexdsp.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/$SRC/libspeexdsp/.libs" make -C "$SRC" check
			test -e "$ROOT/usr/lib/libspeexdsp.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/speex/speex_resampler.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" speexdsp
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
