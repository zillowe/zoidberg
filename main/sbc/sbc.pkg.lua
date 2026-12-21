local version = ZOI.VERSION or "2.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The sha256 kernel.org publishes in its signed sha256sums.asc for
-- /pub/linux/bluetooth. Arch Linux builds the git tag instead; kernel.org's
-- signature covers the uncompressed tarball, which Zoi cannot check.
local sha256 = "a1ada76ef35e5af9c2fbd063754dc9e37a8d989417c6eb1ecebb089b1383ae9e"

-- As Arch Linux builds it (without the tester, which needs libsndfile only to
-- compare reference streams), from the release tarball, so autoreconf is not
-- run. main has libsbc and sbcenc, sbcdec and sbcinfo; dev the headers, .so
-- link and pkg-config file.

metadata({
	name = "sbc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Bluetooth Subband Codec (SBC) library and tools",
	website = "https://www.bluez.org/",
	git = "https://git.kernel.org/pub/scm/bluetooth/sbc.git",
	-- As Arch Linux: the programs GPL, the library LGPL.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marcel Holtmann and the BlueZ developers",
		website = "https://www.bluez.org/",
	},
	-- main: libsbc.so.1, sbcenc, sbcdec and sbcinfo
	-- dev: the headers, libsbc.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "sbcdec", "sbcenc", "sbcinfo" },
		dev = {},
	},
	sub_provides = {
		main = { "libsbc.so" },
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
			libs = { "libsbc.so.1" },
			hints = { dnf = "sbc", pacman = "sbc", apt = "libsbc1" },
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
			url = "https://www.kernel.org/pub/linux/bluetooth/sbc-" .. version .. ".tar.xz",
			sha256 = sha256,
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
					"zoi:@main/sbc",
				},
			},
		},
	},
})

local src = "sbc-" .. version
local dev_files = { "usr/include", "usr/lib/libsbc.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-tester" })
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
	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's checks (as Arch Linux's check()), then a round trip of
		-- generated audio through sbcenc and sbcdec.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libsbc.so.1"
			# A Sun .au header (16-bit PCM, 44.1 kHz, stereo), then noise.
			printf '.snd\000\000\000\030\377\377\377\377\000\000\000\003\000\000\254\104\000\000\000\002' > t.au
			head -c 65536 /dev/urandom >> t.au
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/sbcenc" t.au > t.sbc
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/sbcinfo" t.sbc | grep -qi 'subbands'
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/sbcdec" -f t.out.au t.sbc
			test -s t.out.au
			rm t.au t.sbc t.out.au
		]],
		dev = [[
			test -f "$ROOT/usr/include/sbc/sbc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion sbc)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
