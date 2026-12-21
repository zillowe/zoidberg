local version = ZOI.VERSION or "0.4.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums (and Gentoo's Manifest). Upstream
-- publishes no signature.
local sha512 =
	"cc594bc8d2322922280f915a3c0aa52540cca0350d6498bc96f3f60fd6e53f951e775ea015a44bdb29ec883b46b31a0e5483f6a5c188b02e30008289273c7d03"

-- In core because FFmpeg (as Arch Linux builds it) links it. As Arch Linux
-- builds it: the build system regenerated, libtwolame and the twolame
-- encoder (with libsndfile), no static library. main has the library, the
-- tool and its manual page; dev the header, .so link and pkg-config file.

metadata({
	name = "twolame",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Optimised MPEG Audio Layer 2 (MP2) encoder library and tool",
	website = "https://www.twolame.org/",
	git = "https://github.com/njh/twolame",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Nicholas Humfrey, Mike Cheng and the TwoLAME contributors",
		website = "https://www.twolame.org/",
	},
	-- main: libtwolame.so.0 and twolame
	-- dev: the header, libtwolame.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "twolame" },
		dev = {},
	},
	sub_provides = {
		main = { "libtwolame.so" },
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
			libs = { "libtwolame.so.0" },
			hints = { dnf = "twolame-libs", pacman = "twolame", apt = "libtwolame0" },
		},
	},
	tags = {
		"c",
		"cli",
		"library",
		"audio",
		"codec",
	},
	sources = {
		{
			url = "https://github.com/njh/twolame/releases/download/" .. version .. "/twolame-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/libsndfile:dev",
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
					"zoi:@core/glibc",
					"zoi:@core/libsndfile",
				},
			},
			dev = {
				required = {
					"zoi:@core/twolame",
				},
			},
		},
	},
})

local src = "twolame-" .. version
local dev_files = { "usr/include", "usr/lib/libtwolame.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	sh.run([[rm -rf "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's checks, then an encode of a generated WAV file.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libtwolame.so.0"
			python3 - <<'EOF'
import math, struct, wave
with wave.open("t.wav", "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100)
    w.writeframes(b"".join(struct.pack("<hh", int(9000 * math.sin(i / 7)), 0) for i in range(44100)))
EOF
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/twolame" --quiet t.wav t.mp2
			test -s t.mp2
			rm t.wav t.mp2
		]],
		dev = [[
			test -f "$ROOT/usr/include/twolame.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion twolame)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
