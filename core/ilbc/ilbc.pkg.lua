local version = ZOI.VERSION or "3.0.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (with the Abseil headers of its submodule);
-- the hash matches Gentoo's Manifest (sha512), and the release is checked
-- against its signature by Timothy Gu (Arch Linux's validpgpkeys).
local sha512 =
	"2239a915263c2a73d83836354d42c670e4fe1173a38b3d1a9cef169778038ae5f4901d8202d6c5367d00db76e034e72bcdf6ac81bf0188f6a3f928e7d36d5a31"
local signing_keys = {
	"9456AFC0814A8139E99483517FE6B095B582B0D4",
}

-- iLBC (internet Low Bitrate Codec), the narrowband speech codec, as the
-- WebRTC project's copy that libilbc packages; built as Arch Linux's
-- libilbc (CMake, the bundled Abseil headers, its check run in test()),
-- with Fedora's patch (patches/) that keeps the distribution's compiler
-- flags instead of upstream's. core/ffmpeg links it (--enable-libilbc), as
-- Fedora's ffmpeg does. Split:
--   main: libilbc.so.3 and ilbc_test
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "ilbc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Internet Low Bitrate Codec (iLBC) speech codec library",
	website = "https://github.com/TimothyGu/libilbc",
	git = "https://github.com/TimothyGu/libilbc",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The WebRTC project authors and Timothy Gu",
		website = "https://github.com/TimothyGu/libilbc",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ilbc_test" },
		dev = {},
	},
	sub_provides = {
		main = { "libilbc.so" },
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
			libs = { "libilbc.so.3" },
			hints = { dnf = "ilbc", pacman = "libilbc", apt = "libilbc3" },
		},
	},
	tags = { "c", "library", "audio", "codec", "speech", "voip" },
	sources = {
		{
			url = "https://github.com/TimothyGu/libilbc/releases/download/v"
				.. version
				.. "/libilbc-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
		{ path = "patches/ilbc-flags.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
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
					"zoi:@core/ilbc",
				},
			},
		},
	},
})

local src = "libilbc-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i ../ilbc-flags.patch]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_SHARED_LIBS=ON" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (no copies of
	-- the README files in /usr/share/doc).
	cmake.install("build")
	if sub == "main" then
		files.keep({ "usr/bin/ilbc_test", "usr/lib/libilbc.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libilbc.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/PATENTS")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Arch Linux's check: upstream's sample through the 20 ms mode.
		main = [[
			export LD_LIBRARY_PATH="$PWD/build"
			w="$(mktemp -d "$PWD/ilbc-test.XXXXXX")"
			"$ROOT/usr/bin/ilbc_test" 20 "$SRC/sample.pcm" "$w/sample.ilbc" "$w/decoded.pcm"
			test -s "$w/sample.ilbc"
			test -s "$w/decoded.pcm"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/ilbc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libilbc)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
