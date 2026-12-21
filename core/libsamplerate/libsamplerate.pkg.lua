local version = ZOI.VERSION or "0.2.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest and Arch Linux's sha512sums. The
-- release's signature (David Seifert, upstream's key, also listed by Arch
-- Linux) is checked too.
local sha512 =
	"d23ae54d23209ba22baae9e5fd178dd8e0e99205dada7e7c3a7b3a3d8cf816ed427a411bfeb008427f64da7767d645edce40811f238af11c8c386f5ef25a9f0c"
-- David Seifert's key, which signs libsndfile's releases.
local signing_keys = {
	"31D95CAB6D80D262244A1750A47620E801E47E95",
}

-- As Rocky Linux's libsamplerate and libsamplerate-devel.

metadata({
	name = "libsamplerate",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Sample rate conversion library for audio data (Secret Rabbit Code)",
	website = "https://libsndfile.github.io/libsamplerate/",
	git = "https://github.com/libsndfile/libsamplerate",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Erik de Castro Lopo and the libsndfile contributors",
		website = "https://libsndfile.github.io/libsamplerate/",
	},
	-- main: libsamplerate.so.0
	-- dev: its header, libsamplerate.so, pkg-config file and documentation
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libsamplerate.so" },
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
			libs = { "libsamplerate.so.0" },
			hints = { dnf = "libsamplerate", pacman = "libsamplerate", apt = "libsamplerate0" },
		},
	},
	tags = { "c", "library", "audio", "dsp" },
	sources = {
		{
			url = "https://github.com/libsndfile/libsamplerate/releases/download/" .. version .. "/libsamplerate-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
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
					"zoi:@core/libsamplerate",
				},
			},
		},
	},
})

local src = "libsamplerate-" .. version

function build()
	once.run("built", function()
		-- As Rocky Linux (Arch Linux builds with CMake, the same library).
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
		files.keep({ "usr/lib/libsamplerate.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libsamplerate.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/$SRC/src/.libs" make -C "$SRC" check
			test -e "$ROOT/usr/lib/libsamplerate.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/samplerate.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" samplerate
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
