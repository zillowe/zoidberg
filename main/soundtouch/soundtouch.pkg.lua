local version = ZOI.VERSION or "2.4.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's sha512sums.
-- Arch Linux builds the git tag. Upstream publishes no signature.
local sha512 =
	"2b0293f6cd3dfff4de66a71c01c9278af53df50a90f6ef81701559bc4bb87ab509870e515b534971047eac0c2ff94c33ff480b39d5ae2ca0b8001a0977da2cfa"

-- As Arch Linux builds it: the shared library and soundstretch with CMake,
-- with Arch's patch (patches/) that also installs soundtouch_config.h and
-- soundtouch.m4 as the autotools build did; configure is run once only to
-- generate soundtouch_config.h, as Arch does. main has libSoundTouch and
-- soundstretch; dev the headers, .so link, pkg-config, CMake and m4 files.

metadata({
	name = "soundtouch",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Audio processing library for changing tempo, pitch and playback rate",
	website = "https://www.surina.net/soundtouch/",
	git = "https://codeberg.org/soundtouch/soundtouch",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Olli Parviainen",
		website = "https://www.surina.net/soundtouch/",
	},
	-- main: libSoundTouch.so.2 and soundstretch
	-- dev: the headers, libSoundTouch.so, pkg-config, CMake and m4 files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "soundstretch" },
		dev = {},
	},
	sub_provides = {
		main = { "libSoundTouch.so" },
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
			libs = { "libSoundTouch.so.2" },
			hints = { dnf = "soundtouch", pacman = "soundtouch", apt = "libsoundtouch1" },
		},
	},
	tags = {
		"c++",
		"cli",
		"library",
		"audio",
		"dsp",
	},
	sources = {
		{
			url = "https://www.surina.net/soundtouch/soundtouch-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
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
					"zoi:@main/soundtouch",
				},
			},
		},
	},
})

local src = "soundtouch"
local dev_files = {
	"usr/include",
	"usr/lib/libSoundTouch.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
	"usr/share/aclocal",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/soundtouch-cmake.patch"
			autoreconf -fiv
			./configure --prefix=/usr --enable-shared
		]], { SRC = src })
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

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.TXT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No upstream tests: soundstretch changes the tempo of a generated
		-- WAV file.
		main = [[
			test -e "$ROOT/usr/lib/libSoundTouch.so.2"
			python3 - <<'EOF'
import math, struct, wave
with wave.open("t.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(44100)
    w.writeframes(b"".join(struct.pack("<h", int(9000 * math.sin(i / 9))) for i in range(44100 * 2)))
EOF
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/soundstretch" t.wav t.out.wav -tempo=+50
			test "$(stat -c %s t.out.wav)" -lt "$(stat -c %s t.wav)"
			rm t.wav t.out.wav
		]],
		dev = [[
			test -f "$ROOT/usr/include/soundtouch/SoundTouch.h"
			test -f "$ROOT/usr/include/soundtouch/soundtouch_config.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" soundtouch
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
