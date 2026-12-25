local version = ZOI.VERSION or "0.5.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag. Arch Linux builds the git tag. Upstream
-- publishes no signature. Upstream moved the tag after Fedora took its
-- archive: compared with that one (whose hash Fedora's sources file has),
-- only the version numbers (0.5.0 before) and README.md's change log differ.
local sha512 =
	"fc828b26856d8b68152a48d622f38b891515503efcea0c2925a6090782b2e83db4bf5a8c3822c3c145a53d6aa85ca66ce87781a2dc4989a1de6c094385795f1a"

-- As Arch Linux builds it: libWildMidi (with SoundFont 2 and Yamaha SMAF
-- support) and the wildmidi player with ALSA and OSS output, and the
-- WildMIDI.pc name some programs look for (Arch's link). main has the
-- library, player and manual pages; dev the header, .so link, pkg-config
-- and CMake files. WildMIDI needs GUS patches (a timidity.cfg) to play
-- anything; none are packaged with it, as in Arch.

metadata({
	name = "wildmidi",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Software MIDI synthesizer library and player",
	website = "https://github.com/Mindwerks/wildmidi",
	git = "https://github.com/Mindwerks/wildmidi",
	-- As Arch Linux: the player GPL, the library LGPL.
	license = "GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Chris Ison, Bret Curtis and the WildMIDI developers",
		website = "https://github.com/Mindwerks/wildmidi",
	},
	-- main: libWildMidi.so.2 and wildmidi
	-- dev: the header, libWildMidi.so, pkg-config and CMake files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "wildmidi" },
		dev = {},
	},
	sub_provides = {
		main = { "libWildMidi.so" },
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
			libs = { "libWildMidi.so.2" },
			hints = { dnf = "wildmidi-libs", pacman = "wildmidi", apt = "libwildmidi2" },
		},
	},
	tags = {
		"c",
		"cli",
		"library",
		"audio",
		"midi",
	},
	sources = {
		{
			url = "https://github.com/Mindwerks/wildmidi/archive/wildmidi-" .. version .. ".tar.gz",
			name = "wildmidi-" .. version .. ".tar.gz",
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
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
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/wildmidi",
				},
			},
		},
	},
})

local src = "wildmidi-wildmidi-" .. version
local dev_files = { "usr/include", "usr/lib/libWildMidi.so", "usr/lib/pkgconfig", "usr/lib/cmake" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DWANT_ALSA=ON",
			"-DWANT_OSS=ON",
			"-DWANT_SNDIO=OFF",
			"-DWANT_OPENAL=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	sh.run([[ln -s wildmidi.pc "$ROOT/usr/lib/pkgconfig/WildMIDI.pc"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- No upstream tests that run without GUS patches: the library
	-- initialises and reports its version, and the player its own.
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libWildMidi.so.2"
			cat > t.c <<'EOF'
#include <wildmidi_lib.h>
int main(void) { return WildMidi_GetVersion() > 0 ? 0 : 1; }
EOF
			cc t.c -o t -I"$SRC/include" -Ibuild/include -L"$ROOT/usr/lib" -l:libWildMidi.so.2
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/wildmidi" -v | grep -q "$VER"
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/wildmidi_lib.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion WildMIDI)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
