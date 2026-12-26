local version = ZOI.VERSION or "0.2.21"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD (sha256) for VideoLAN's GitLab
-- archive of the tag. Upstream publishes no signature.
local sha256 = "3a177d3b1cf4bf9ed74229c97e1e7571552682a0d441268cf75a6a066b4a813d"

-- As Arch Linux builds it (Meson, lz4, libmicrohttpd, the tools, upstream's
-- tests with Arch Linux's patch that skips the multicast ones, which need a
-- network; patches/, matching its sha256sums): AES encryption and SRP
-- authentication with Mbed TLS 3 (@main/mbedtls3, found through its CMake
-- package and headers under /usr/include/mbedtls3, as Arch Linux) and the
-- system cJSON (@main/cjson) instead of the bundled copies.
-- Split:
--   main:  librist.so.4
--   dev:   the headers, librist.so and the pkg-config file
--   tools: ristsender, ristreceiver, rist2rist, udp2udp
-- core/ffmpeg links it (--enable-librist).

metadata({
	name = "librist",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Reliable Internet Stream Transport (RIST) protocol library",
	website = "https://code.videolan.org/rist/librist",
	git = "https://code.videolan.org/rist/librist.git",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The RIST project and the librist contributors",
		website = "https://code.videolan.org/rist/librist",
	},
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "rist2rist", "ristreceiver", "ristsender", "udp2udp" },
	},
	sub_provides = {
		main = { "librist.so" },
		dev = {},
		tools = {},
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
			libs = { "librist.so.4" },
			hints = { dnf = "librist", pacman = "librist", apt = "librist4" },
		},
	},
	tags = { "c", "library", "cli", "network", "streaming", "video" },
	sources = {
		{
			url = "https://code.videolan.org/rist/librist/-/archive/v"
				.. version
				.. "/librist-v"
				.. version
				.. ".tar.bz2",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- Meson finds Mbed TLS through its CMake package.
					"zoi:@core/cmake",
					"zoi:@core/cmocka",
					"zoi:@core/gcc",
					"zoi:@core/libmicrohttpd",
					"zoi:@core/lz4",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/cjson:dev",
					"zoi:@main/mbedtls3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/lz4",
					"zoi:@main/cjson",
					"zoi:@main/mbedtls3",
				},
			},
			dev = {
				required = {
					"zoi:@core/librist",
					-- Its .pc files require these.
					"zoi:@main/cjson:dev",
				},
			},
			tools = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libmicrohttpd",
					"zoi:@core/librist",
				},
			},
		},
	},
})

local src = "librist-v" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/010-librist-disable-multicast-tests.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- As Arch Linux: Mbed TLS 3's headers and CMake package from their
		-- versioned directories.
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-} -isystem/usr/include/mbedtls3"
			meson setup "$SRC" build \
				--prefix=/usr \
				--libdir=lib \
				--libexecdir=lib \
				--sbindir=bin \
				--buildtype=plain \
				--auto-features=enabled \
				--wrap-mode=nodownload \
				-Db_pie=true \
				--cmake-prefix-path=/usr/lib/mbedtls3/cmake \
				-Duse_mbedtls=true \
				-Dbuiltin_mbedtls=false \
				-Duse_gnutls=false \
				-Dbuiltin_cjson=false \
				-Dtest=true
		]],
			{ SRC = src }
		)
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/librist.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/librist.so", "usr/lib/pkgconfig" })
	elseif sub == "tools" then
		files.keep({ "usr/bin" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			meson test -C build --print-errorlogs --no-rebuild
			test -e "$ROOT/usr/lib/librist.so.4"
			readelf -d "$ROOT/usr/lib/librist.so.4" | grep -qF '[libmbedcrypto.so.16]'
			readelf -d "$ROOT/usr/lib/librist.so.4" | grep -qF '[libcjson.so.1]'
		]],
		dev = [[
			test -f "$ROOT/usr/include/librist/librist.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" librist
		]],
		tools = [[
			LD_LIBRARY_PATH="$PWD/build" "$ROOT/usr/bin/ristsender" --help 2>&1 | grep -qi 'rist'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
