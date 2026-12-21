local version = ZOI.VERSION or "0.8.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Fedora's "free" tarball: upstream's v0.8.0 archive without src_main, the
-- Main profile's sources (Fedora's xevd_gen_free_tarball.sh removes only
-- that directory). It comes from Fedora's lookaside cache, by the sha512
-- of Fedora's sources file. Upstream signs nothing.
local sha512 =
	"28330cfc70b5d5b258dca7e5212d31b444e922e4e00771126ebf0e408c6a18d9e011751602e0d2d07c2c1d812b3c2643e3c72847b5619e28c37da292dd901083"

-- XEVD, Samsung's fast MPEG-5 Part 1 (EVC, Essential Video Coding)
-- decoder, as Fedora builds it (Arch Linux does not package it): the
-- Baseline profile only (-DSET_PROF=BASE: tools older than 20 years or
-- otherwise freely usable; the Main profile adds patented tools, so its
-- sources are not even in the tarball), with Fedora's patch (patches/)
-- that bounds the trace helpers' string copies. Upstream builds with
-- -Werror, which a newer compiler's warnings would turn into build
-- failures; it is dropped. The decoder program is linked statically to
-- the library, as upstream builds it. core/ffmpeg links it
-- (--enable-libxevdb), as Fedora's ffmpeg does. Split:
--   main: libxevdb.so.0 and xevdb_app
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "xevd",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "MPEG-5 EVC (Essential Video Coding) decoder, Baseline profile",
	website = "https://github.com/mpeg5/xevd",
	git = "https://github.com/mpeg5/xevd",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Samsung Electronics and the XEVD contributors",
		website = "https://github.com/mpeg5/xevd",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "xevdb_app" },
		dev = {},
	},
	sub_provides = {
		main = { "libxevdb.so" },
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
			libs = { "libxevdb.so.0" },
			hints = { dnf = "xevd-libs" },
		},
	},
	tags = { "c", "library", "video", "codec", "evc" },
	sources = {
		{
			url = "https://src.fedoraproject.org/repo/pkgs/xevd/xevd-free-"
				.. version
				.. ".tar.gz/sha512/"
				.. sha512
				.. "/xevd-free-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/xevd-format-overflow.patch" },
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
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/xevd",
				},
			},
		},
	},
})

local src = "xevd-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i ../xevd-format-overflow.patch
			sed -i 's/ -Werror / /' CMakeLists.txt
			# no git checkout: upstream's CMake reads the version from here
			echo "v$VER" > version.txt
		]],
			{ SRC = src, VER = version }
		)
	end)
end

function build()
	once.run("built", function()
		-- The kernels (SSE/AVX or NEON) follow CMAKE_SYSTEM_PROCESSOR.
		cmake.configure(src, "build", { "-DSET_PROF=BASE" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; not the
	-- static library (in /usr/lib/xevdb).
	cmake.install("build")
	files.remove({ "usr/lib/xevdb" })
	if sub == "main" then
		files.keep({ "usr/bin", "usr/lib/libxevdb.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libxevdb.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The decoder runs (core/xeve's test decodes a stream with it).
		main = [[
			test -e "$ROOT/usr/lib/libxevdb.so.0"
			{ "$ROOT/usr/bin/xevdb_app" --help 2>&1 || true; } | grep -q -- '--input'
		]],
		dev = [[
			test -f "$ROOT/usr/include/xevdb/xevd.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion xevdb)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
