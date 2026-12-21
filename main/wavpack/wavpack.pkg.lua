local version = ZOI.VERSION or "5.9.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums. Upstream publishes no signature.
local sha512 =
	"04c07d98c806926fb91df0267f5c994444503d875222d54990af60e987580bf4c3cc283c3c35381d04aee6e0c175277d87157d87c840bb90fc830dd3f82b9e3e"

-- As Arch Linux builds it: the portable C code (--disable-asm, so the build
-- is the same on every architecture), the wavpack, wvunpack, wvgain and
-- wvtag tools and their manual pages. main has the library and tools; dev
-- the headers, .so link and pkg-config file.

metadata({
	name = "wavpack",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Audio compression format with lossless, lossy and hybrid modes",
	website = "https://www.wavpack.com/",
	git = "https://github.com/dbry/WavPack",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Bryant",
		website = "https://www.wavpack.com/",
	},
	-- main: libwavpack.so.1, wavpack, wvunpack, wvgain and wvtag
	-- dev: the header, libwavpack.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "wavpack", "wvgain", "wvtag", "wvunpack" },
		dev = {},
	},
	sub_provides = {
		main = { "libwavpack.so" },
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
			libs = { "libwavpack.so.1" },
			commands = { "wavpack", "wvunpack" },
			hints = { dnf = "wavpack", pacman = "wavpack", apt = "wavpack" },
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
			url = "https://github.com/dbry/WavPack/releases/download/" .. version .. "/wavpack-" .. version .. ".tar.xz",
			sha512 = sha512,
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
					"zoi:@main/wavpack",
				},
			},
		},
	},
})

local src = "wavpack-" .. version
local dev_files = { "usr/include", "usr/lib/libwavpack.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-asm", "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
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
		-- A lossless round trip of a generated WAV file.
		main = [[
			test -e "$ROOT/usr/lib/libwavpack.so.1"
			python3 - <<'EOF'
import math, struct, wave
with wave.open("t.wav", "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100)
    w.writeframes(b"".join(struct.pack("<hh", int(9000 * math.sin(i / 7)), int(9000 * math.cos(i / 5))) for i in range(44100)))
EOF
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/wavpack" -q t.wav -o t.wv
			"$ROOT/usr/bin/wvunpack" -q t.wv -o t.out.wav
			cmp t.wav t.out.wav
			rm t.wav t.wv t.out.wav
		]],
		dev = [[
			test -f "$ROOT/usr/include/wavpack/wavpack.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion wavpack)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
