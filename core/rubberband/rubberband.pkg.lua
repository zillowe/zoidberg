local version = ZOI.VERSION or "4.0.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD (sha512) for GitHub's archive of
-- the tag. Upstream publishes no signature.
local sha512 =
	"f581e900a71f78fde3361d2bed2fe165952c2ca087168c5f4e4994586bd832267eea58e0662a74b6a7430bc361fe80b5307b2ee6bf631a3561a8cba86e1cd3f2"

-- As Arch Linux builds it (Meson, FFTW, libsamplerate, the command-line
-- programs with libsndfile, the LADSPA and LV2 plugins, the latter with
-- main/lv2, and the Vamp plugin, with main/vamp-plugin-sdk), split as Arch
-- Linux splits it, with these differences: the Java (JNI) binding is off
-- (no JDK in core), and upstream's tests are not built (they need Boost).
--   main:   librubberband.so.3
--   dev:    the headers, librubberband.so and the pkg-config file
--   utils:  rubberband and rubberband-r3
--   ladspa: the LADSPA pitch-shifter plugin and its RDF description
--   lv2:    the LV2 pitch-shifter plugin bundle
--   vamp:   the Vamp analysis plugin and its category file
-- core/ffmpeg links it (--enable-librubberband).

metadata({
	name = "rubberband",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Audio time-stretching and pitch-shifting library",
	website = "https://breakfastquay.com/rubberband/",
	git = "https://github.com/breakfastquay/rubberband",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Particular Programs (Breakfast Quay)",
		website = "https://breakfastquay.com/",
	},
	sub_packages = { "main", "dev", "utils", "ladspa", "lv2", "vamp" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		utils = { "rubberband", "rubberband-r3" },
		ladspa = {},
		lv2 = {},
		vamp = {},
	},
	sub_provides = {
		main = { "librubberband.so" },
		dev = {},
		utils = {},
		ladspa = {},
		lv2 = {},
		vamp = {},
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
			libs = { "librubberband.so.3" },
			hints = { dnf = "rubberband", pacman = "rubberband", apt = "librubberband3" },
		},
		utils = {
			commands = { "rubberband" },
			hints = { dnf = "rubberband", pacman = "rubberband", apt = "rubberband-cli" },
		},
	},
	tags = { "c++", "library", "cli", "audio", "dsp" },
	sources = {
		{
			url = "https://github.com/breakfastquay/rubberband/archive/v" .. version .. ".tar.gz",
			name = "rubberband-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fftw:dev",
					"zoi:@core/gcc",
					"zoi:@core/ladspa:dev",
					"zoi:@core/libsamplerate:dev",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/lv2",
					"zoi:@main/vamp-plugin-sdk:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fftw:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libsamplerate",
				},
			},
			dev = {
				required = {
					"zoi:@core/rubberband",
					-- Its .pc files require these.
					"zoi:@core/fftw:dev",
					"zoi:@core/libsamplerate:dev",
				},
			},
			utils = {
				required = {
					"zoi:@core/fftw:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libsamplerate",
					"zoi:@core/libsndfile",
				},
			},
			ladspa = {
				required = {
					"zoi:@core/fftw:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libsamplerate",
				},
			},
			lv2 = {
				required = {
					"zoi:@core/fftw:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libsamplerate",
				},
			},
			vamp = {
				required = {
					"zoi:@core/fftw:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libsamplerate",
					"zoi:@main/vamp-plugin-sdk",
				},
			},
		},
	},
})

local src = "rubberband-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dfft=fftw",
			"-Dresampler=libsamplerate",
			"-Dladspa=enabled",
			"-Dcmdline=enabled",
			"-Dlv2=enabled",
			"-Dvamp=enabled",
			"-Djni=disabled",
			"-Dtests=disabled",
			"-Ddefault_library=shared",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/librubberband.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/librubberband.so", "usr/lib/pkgconfig" })
	elseif sub == "utils" then
		files.keep({ "usr/bin" })
	elseif sub == "ladspa" then
		files.keep({ "usr/lib/ladspa", "usr/share/ladspa" })
	elseif sub == "lv2" then
		files.keep({ "usr/lib/lv2" })
	elseif sub == "vamp" then
		files.keep({ "usr/lib/vamp" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/librubberband.so.3" | grep -q 'libfftw3'
			readelf -d "$ROOT/usr/lib/librubberband.so.3" | grep -q 'libsamplerate'
		]],
		dev = [[
			test -f "$ROOT/usr/include/rubberband/rubberband-c.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion rubberband)" = "$VER"
		]],
		-- One second of silence (16-bit mono WAV) stretched to twice its
		-- length by the staged program (--tempo 2 would halve it).
		utils = [[
			export LD_LIBRARY_PATH="$PWD/build"
			w="$(mktemp -d "$PWD/rb-test.XXXXXX")"
			{
				printf 'RIFF\044\161\002\000WAVEfmt \020\000\000\000\001\000\001\000\104\254\000\000\210\130\001\000\002\000\020\000data\000\161\002\000'
				head -c 160000 /dev/zero
			} > "$w/in.wav"
			"$ROOT/usr/bin/rubberband" --time 2 "$w/in.wav" "$w/out.wav"
			test "$(wc -c < "$w/out.wav")" -gt 300000
			rm -rf "$w"
		]],
		ladspa = [[
			ls "$ROOT"/usr/lib/ladspa/ladspa-rubberband.so >/dev/null
			test -f "$ROOT/usr/share/ladspa/rdf/ladspa-rubberband.rdf"
		]],
		lv2 = [[
			test -f "$ROOT/usr/lib/lv2/rubberband.lv2/manifest.ttl"
			ls "$ROOT"/usr/lib/lv2/rubberband.lv2/lv2-rubberband.so >/dev/null
		]],
		-- The Vamp SDK's host finds the staged plugin.
		vamp = [[
			test -f "$ROOT/usr/lib/vamp/vamp-rubberband.cat"
			LD_LIBRARY_PATH="$PWD/build" VAMP_PATH="$ROOT/usr/lib/vamp" vamp-simple-host --list | grep -qiE 'rubber ?band'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
