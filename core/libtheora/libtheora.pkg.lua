local version = ZOI.VERSION or "1.2.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's release
-- tarball. Upstream publishes no signature.
local sha512 =
	"2f64006b645df1bf0d4d8dd3f35bdce4d92bf676f1bc4acc050ea5add1c7363c87548206f089a30898bf551cc447ba0c7a15d10b50061fd8a98902697499a288"

-- As Arch Linux builds it (the release's configure), with upstream's tests.
-- Not built: the example programs, which Arch Linux builds but does not
-- install (they need SDL), the LaTeX specification and the Doxygen API
-- documentation. The static libraries are dropped.
-- core/ffmpeg links it (--enable-libtheora).

metadata({
	name = "libtheora",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Theora video codec library",
	website = "https://www.theora.org/",
	git = "https://gitlab.xiph.org/xiph/theora",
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
	-- main: libtheora.so.1, libtheoradec.so.2 and libtheoraenc.so.2
	-- dev: the headers, .so links and pkg-config files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libtheora.so", "libtheoradec.so", "libtheoraenc.so" },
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
			libs = { "libtheoradec.so.2", "libtheoraenc.so.2" },
			hints = { dnf = "libtheora", pacman = "libtheora", apt = "libtheora0" },
		},
	},
	tags = { "c", "library", "video", "codec", "xiph" },
	sources = {
		{
			url = "https://downloads.xiph.org/releases/theora/libtheora-" .. version .. ".tar.gz",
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
					"zoi:@core/libtheora",
				},
			},
		},
	},
})

local src = "libtheora-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--disable-examples",
			"--disable-spec",
			"--disable-doc",
		})
		autotools.as_needed(src)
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
		files.keep({ "usr/lib/lib*.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/lib*.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (encoder and decoder round trips).
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libtheoradec.so.2"
			test -e "$ROOT/usr/lib/libtheoraenc.so.2"
		]],
		dev = [[
			test -f "$ROOT/usr/include/theora/theoraenc.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" theoradec theoraenc
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
