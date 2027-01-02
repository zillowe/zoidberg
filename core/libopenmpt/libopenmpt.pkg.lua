local version = ZOI.VERSION or "0.8.11"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD and Gentoo's Manifest
-- (sha512) for upstream's autotools release tarball. Upstream publishes no
-- signature.
local sha512 =
	"c8a8421fd0e6034ba1ba82211904c153ad2c22396a8aaae4f4592789d4a98c8d3b616f8dd4029f9b7315742b02da09375ebe031898ef6354d21770c4a86536d6"

-- As Arch Linux builds it (autotools, --as-needed, mpg123, Ogg/Vorbis and
-- zlib for the library; openmpt123 with PulseAudio, PortAudio (main/portaudio),
-- libsndfile and FLAC output), with upstream's tests. The Doxygen
-- documentation is not built.
-- Split so the library does not pull in openmpt123's audio outputs:
--   main:  libopenmpt.so.0
--   dev:   the headers, libopenmpt.so and the pkg-config file
--   utils: openmpt123 and its manual page
-- core/ffmpeg links it (--enable-libopenmpt).

metadata({
	name = "libopenmpt",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to render tracker music (MOD, XM, S3M, IT, MPTM, ...)",
	website = "https://lib.openmpt.org/libopenmpt/",
	git = "https://github.com/OpenMPT/openmpt",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenMPT developers",
		website = "https://openmpt.org/",
	},
	sub_packages = { "main", "dev", "utils" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		utils = { "openmpt123" },
	},
	sub_provides = {
		main = { "libopenmpt.so" },
		dev = {},
		utils = {},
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
			libs = { "libopenmpt.so.0" },
			hints = { dnf = "libopenmpt", pacman = "libopenmpt", apt = "libopenmpt0t64" },
		},
		utils = {
			commands = { "openmpt123" },
			hints = { dnf = "openmpt123", pacman = "libopenmpt", apt = "openmpt123" },
		},
	},
	tags = { "c++", "library", "cli", "audio", "music", "tracker" },
	sources = {
		{
			url = "https://lib.openmpt.org/files/libopenmpt/src/libopenmpt-" .. version .. "+release.autotools.tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- portaudio-2.0.pc links -lasound
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/autoconf",
					"zoi:@core/autoconf-archive",
					"zoi:@core/automake",
					"zoi:@core/flac:dev",
					"zoi:@core/gcc",
					"zoi:@core/help2man",
					"zoi:@core/libogg:dev",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/libtool",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/make",
					"zoi:@core/mpg123:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/zlib",
					"zoi:@main/portaudio:dev",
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
					"zoi:@core/libogg",
					"zoi:@core/libvorbis",
					"zoi:@core/mpg123:libs",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/libopenmpt",
					-- Its .pc files require these.
					"zoi:@core/libogg:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/mpg123:dev",
				},
			},
			utils = {
				required = {
					"zoi:@core/flac:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libopenmpt",
					"zoi:@core/libsndfile",
					"zoi:@core/pulseaudio:libs",
					"zoi:@main/portaudio",
				},
			},
		},
	},
})

local src = "libopenmpt-" .. version .. "+release.autotools"

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
		autotools.configure(src, {
			"--disable-static",
			"--disable-doxygen-doc",
			"--with-portaudio",
			"--with-portaudiocpp",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives or duplicated documentation.
	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/share/doc" })
	if sub == "main" then
		files.keep({ "usr/lib/libopenmpt.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libopenmpt.so", "usr/lib/pkgconfig" })
	elseif sub == "utils" then
		files.keep({ "usr/bin", "usr/share/man/man1" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()).
		main = [[
			make -C "$SRC" -k check
			test -e "$ROOT/usr/lib/libopenmpt.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libopenmpt/libopenmpt.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libopenmpt
		]],
		utils = [[
			LD_LIBRARY_PATH="$PWD/$SRC/.libs" "$ROOT/usr/bin/openmpt123" --version | grep -q 'libopenmpt'
			readelf -d "$ROOT/usr/bin/openmpt123" | grep -q 'libpulse'
			readelf -d "$ROOT/usr/bin/openmpt123" | grep -q 'libportaudio'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
