local version = ZOI.VERSION or "1.1.3"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Fedora's sources file. Arch
-- Linux builds the git tag. Upstream publishes no signature.
local sha512 =
	"0f06367651b2ebd5e5e8f8e6256fd818646f6674e5bd278ba224c2fdbce7e4b6985d8ef1c5e69aee2fdbeeb4f790fb1e80529d3f8da9fc2dff98e9b8f90d4bdb"

-- As Arch Linux builds it (the library, the elc3 and dlc3 tools and the
-- Python bindings), split as Fedora splits it:
--   main:   liblc3.so.1, elc3 and dlc3
--   python: the lc3 Python module (ctypes bindings to liblc3)
--   dev:    the headers, liblc3.so and pkg-config file

metadata({
	name = "liblc3",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Low Complexity Communication Codec (LC3) library and tools, for Bluetooth LE Audio",
	website = "https://github.com/google/liblc3",
	git = "https://github.com/google/liblc3",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google",
		website = "https://github.com/google/liblc3",
	},
	sub_packages = { "main", "python", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dlc3", "elc3" },
		python = {},
		dev = {},
	},
	sub_provides = {
		main = { "liblc3.so" },
		python = {},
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
			libs = { "liblc3.so.1" },
			hints = { dnf = "liblc3", pacman = "liblc3", apt = "liblc3-1" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"codec",
		"bluetooth",
	},
	sources = {
		{
			url = "https://github.com/google/liblc3/archive/v" .. version .. "/liblc3-" .. version .. ".tar.gz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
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
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/liblc3",
				},
			},
			dev = {
				required = {
					"zoi:@main/liblc3",
				},
			},
		},
	},
})

local src = "liblc3-" .. version
local python_files = { "usr/lib/python*" }
local dev_files = { "usr/include", "usr/lib/liblc3.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dpython=true",
			"-Dtools=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(python_files)
		files.remove(dev_files)
		sh.run([[install -Dm644 "$SRC/README.md" -t "$ROOT/usr/share/doc/liblc3"]], { SRC = src })
	elseif sub == "python" then
		files.keep(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The Meson build defines no tests (Arch Linux's check() runs none):
		-- a round trip of a generated WAV file through elc3 and dlc3.
		main = [[
			test -e "$ROOT/usr/lib/liblc3.so.1"
			python3 - <<'EOF'
import math, struct, wave
with wave.open("t.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(48000)
    w.writeframes(b"".join(struct.pack("<h", int(8000 * math.sin(i / 10))) for i in range(48000)))
EOF
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/elc3" -b 96000 t.wav t.lc3
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/dlc3" t.lc3 t.out.wav
			test -s t.out.wav
			rm t.wav t.lc3 t.out.wav
		]],
		python = [[
			ls "$ROOT"/usr/lib/python3*/site-packages/lc3.py >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/lc3.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" lc3
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
