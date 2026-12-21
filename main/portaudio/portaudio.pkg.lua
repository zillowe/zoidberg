local version = ZOI.VERSION or "19.7.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; matches Arch Linux's sha512sums. Upstream
-- publishes no signature.
local sha512 =
	"7e347a174109b661a685bcd617cc8fe00929c6fbf28f142fd7709a8ddbb9b5ed6e805be6647a44b4b9441b79e3474561de6f8e351b4ffc024952ed3e0e27ac1c"

-- As Arch Linux builds it: the build system regenerated (the library and
-- the C++ binding), ALSA and JACK host APIs, the C++ binding (libportaudiocpp),
-- a serial build (upstream's Makefile is not parallel-safe). main has the
-- libraries; dev the headers, .so links and pkg-config files.

metadata({
	name = "portaudio",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable cross-platform audio I/O library",
	website = "https://www.portaudio.com/",
	git = "https://github.com/PortAudio/portaudio",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ross Bencina, Phil Burk and the PortAudio developers",
		website = "https://www.portaudio.com/",
	},
	-- main: libportaudio.so.2 and libportaudiocpp.so.0
	-- dev: the headers, .so links and pkg-config files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libportaudio.so", "libportaudiocpp.so" },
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
			libs = { "libportaudio.so.2" },
			hints = { dnf = "portaudio", pacman = "portaudio", apt = "libportaudio2" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
	},
	sources = {
		{
			url = "https://github.com/PortAudio/portaudio/archive/v" .. version .. "/portaudio-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/jack2:dev",
					"zoi:@core/libtool",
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
					"zoi:@core/alsa/lib",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/jack2",
				},
			},
			dev = {
				required = {
					"zoi:@main/portaudio",
				},
			},
		},
	},
})

local src = "portaudio-" .. version
local dev_files = { "usr/include", "usr/lib/libportaudio*.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[
			(cd "$SRC/bindings/cpp" && autoreconf -fiv)
			cd "$SRC" && autoreconf -fiv
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[
			cd "$SRC"
			./configure --prefix=/usr --enable-cxx --disable-static
			make -j1
		]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" -j1 DESTDIR="$ROOT" install]], { SRC = src })
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
		sh.run([[install -Dm644 "$SRC"/README.* -t "$ROOT/usr/share/doc/portaudio/"]], { SRC = src })
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- No upstream tests that run without audio hardware: a program that
	-- initialises PortAudio and finds its ALSA host API, against the staged
	-- library, and the JACK host API's symbols (JACK needs a running server
	-- to list itself).
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libportaudio.so.2"
			test -e "$ROOT/usr/lib/libportaudiocpp.so.0"
			cat > t.c <<'EOF'
#include <portaudio.h>
#include <stdio.h>
#include <string.h>
int main(void) {
	int alsa = 0;
	if (Pa_Initialize() != paNoError) return 1;
	for (int i = 0; i < Pa_GetHostApiCount(); i++) {
		const PaHostApiInfo *h = Pa_GetHostApiInfo(i);
		alsa |= h->type == paALSA;
	}
	Pa_Terminate();
	return alsa ? 0 : 2;
}
EOF
			cc t.c -o t -I"$SRC/include" -L"$ROOT/usr/lib" -l:libportaudio.so.2
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			nm -D "$ROOT/usr/lib/libportaudio.so.2" | grep -q ' T PaJack_'
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/portaudio.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" portaudio-2.0 portaudiocpp
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
