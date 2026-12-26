local version = ZOI.VERSION or "2.6.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; matches Arch Linux's sha512sums (and
-- Gentoo's Manifest). Upstream publishes no signature.
local sha512 =
	"7e29c33ab09b388ab6f2e0180fe77f13b6eda7a8105e4a52593d75aad5ec9eff307ed352c39bfe1ffa9d36da55d094d5f59521e12ce6a14f3a4779759f10d917"
-- GCEM (header-only compile-time math), the commit the tag pins as its git
-- submodule, which GitHub's archive leaves out; the hash matches Gentoo's
-- Manifest, which fetches it the same way.
local gcem_commit = "012ae73c6d0a2cb09ffe86475f5c6fba3926e200"
local gcem_sha512 =
	"5a5492add2669d7efd69772f5084edc59d8f80421463be9cc994bb4972a63b210eb132158c98fcdb16e8dc16194a3503133f0e714efdcc954c5ef0851f0e4f05"

-- As Arch Linux builds it: ALSA, JACK, PulseAudio, PipeWire, PortAudio,
-- OSS, SDL3 (core/sdl3), D-Bus, systemd, readline, libsndfile, LADSPA,
-- OpenMP, the C++11 OS layer (no GLib), native DLS support, the daemon's
-- environment file in /etc/conf.d and its systemd user unit. Left off: the
-- Signalsmith reverb and limiter (a separate download Arch Linux does not
-- build either). main has libfluidsynth, the
-- fluidsynth program and unit; dev the headers, .so link, pkg-config and
-- CMake files.

metadata({
	name = "fluidsynth",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Real-time software synthesizer based on the SoundFont 2 specifications",
	website = "https://www.fluidsynth.org/",
	git = "https://github.com/FluidSynth/fluidsynth",
	-- FluidSynth is LGPL; the bundled GCEM headers are Apache-2.0.
	license = "LGPL-2.1-or-later AND Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peter Hanappe, Tom Moebert and the FluidSynth developers",
		website = "https://www.fluidsynth.org/",
	},
	-- main: libfluidsynth.so.3, fluidsynth and its user unit
	-- dev: the headers, libfluidsynth.so, pkg-config and CMake files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fluidsynth" },
		dev = {},
	},
	sub_provides = {
		main = { "libfluidsynth.so", "soundfont-synthesizer" },
		dev = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/conf.d/fluidsynth" },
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
			libs = { "libfluidsynth.so.3" },
			commands = { "fluidsynth" },
			hints = { dnf = "fluidsynth", pacman = "fluidsynth", apt = "fluidsynth" },
		},
	},
	tags = {
		"c",
		"cli",
		"library",
		"audio",
		"midi",
		"synthesizer",
	},
	sources = {
		{
			url = "https://github.com/FluidSynth/fluidsynth/archive/v" .. version .. "/fluidsynth-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/kthohr/gcem/archive/" .. gcem_commit .. ".tar.gz",
			name = "gcem-" .. gcem_commit .. ".tar.gz",
			sha512 = gcem_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/cmake",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/jack2:dev",
					"zoi:@core/ladspa:dev",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/readline",
					"zoi:@core/sdl3:dev",
					"zoi:@core/systemd",
					"zoi:@main/pipewire:dev",
					"zoi:@main/portaudio:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/jack2",
					"zoi:@core/libsndfile",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/readline",
					"zoi:@core/sdl3",
					"zoi:@core/systemd:libs",
					"zoi:@main/pipewire:libs",
					"zoi:@main/portaudio",
				},
			},
			dev = {
				required = {
					"zoi:@main/fluidsynth",
					-- Its .pc files require these.
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/jack2:dev",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/sdl3:dev",
					"zoi:@main/pipewire:dev",
					"zoi:@main/portaudio:dev",
				},
			},
		},
	},
})

local src = "fluidsynth-" .. version
local dev_files = { "usr/include", "usr/lib/libfluidsynth.so", "usr/lib/pkgconfig", "usr/lib/cmake" }

function prepare()
	once.run("prepared", function()
		-- As Gentoo: GCEM where the submodule goes.
		sh.run([[
			rmdir "$SRC/gcem"
			ln -sfT "../gcem-$GCEM" "$SRC/gcem"
		]], { SRC = src, GCEM = gcem_commit })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DFLUID_DAEMON_ENV_FILE=/etc/conf.d/fluidsynth",
			"-DLIB_SUFFIX=",
			"-Denable-ladspa=ON",
			"-Denable-portaudio=ON",
			"-Denable-pipewire=ON",
			"-Denable-sdl3=ON",
			"-Denable-signalsmith=OFF",
			"-Dosal=cpp11",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		sh.run([[
			install -Dm644 build/fluidsynth.service -t "$ROOT/usr/lib/systemd/user/"
			install -Dm644 build/fluidsynth.conf "$ROOT/etc/conf.d/fluidsynth"
			install -Dm644 "$SRC/AUTHORS" "$SRC/README.md" "$SRC/THANKS" -t "$ROOT/usr/share/doc/fluidsynth/"
		]], { SRC = src })
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
	zlicense("gcem-" .. gcem_commit .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- program.
		main = [[
			cmake --build build --target check
			test -e "$ROOT/usr/lib/libfluidsynth.so.3"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/fluidsynth" --version | grep -q "$VER"
			test -f "$ROOT/usr/lib/systemd/user/fluidsynth.service"
			readelf -d "$ROOT/usr/lib/libfluidsynth.so.3" | grep -q 'libSDL3'
			(LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/fluidsynth" -a help 2>&1 || true) | grep -q 'sdl3'
		]],
		dev = [[
			test -f "$ROOT/usr/include/fluidsynth.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion fluidsynth)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
