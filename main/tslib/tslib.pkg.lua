local version = ZOI.VERSION or "1.24"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches upstream's published .sha512 file and Alpine Linux's sha512sums;
-- the release is also checked against its signature.
local sha512 =
	"97bebcd900863222e127d2bc8fd6a8db95b5256e5423d17938b88786da264eae0dcc8456320af01496f183d356491579fb404578d3a02b50de5c9633369c42d5"
-- Martin Kepplinger (listed by Arch Linux). The release is signed with his
-- signing subkey 45352AD9973658B23BA379F702F708E4A5064D6B, which expired in
-- January 2026, after the release (November 2025); the key file is the
-- one keys.openpgp.org serves, which carries that subkey.
local signing_keys = {
	"F2082B880F9E423934686E3F500398DF5AB387D3",
}

-- As Arch Linux builds it: the library, its filter and input plugins in
-- /usr/lib/ts, the /etc/ts.conf configuration and the calibration and test
-- tools. Qt 6's evdev touch support links it (Arch Linux's qt6-base).

metadata({
	name = "tslib",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Touchscreen access library",
	website = "https://github.com/libts/tslib",
	git = "https://github.com/libts/tslib",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martin Kepplinger and the tslib contributors",
		website = "https://github.com/libts/tslib",
	},
	bins = {
		"ts_calibrate",
		"ts_conf",
		"ts_finddev",
		"ts_harvest",
		"ts_print",
		"ts_print_mt",
		"ts_print_raw",
		"ts_test",
		"ts_test_mt",
		"ts_uinput",
		"ts_verify",
	},
	provides = { "libts.so" },
	backup = { "${usrroot}/etc/ts.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libts.so.0" },
		hints = { dnf = "tslib", pacman = "tslib" },
	},
	tags = { "c", "library", "input", "touchscreen" },
	sources = {
		{
			url = "https://github.com/libts/tslib/releases/download/" .. version .. "/tslib-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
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
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "tslib-" .. version

function build()
	autotools.configure(src, { "--sysconfdir=/etc" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's check, then the staged library, plugins and configuration.
	sh.run(
		[[
		make -C "$SRC" check
		test -e "$ROOT/usr/lib/libts.so.0"
		test -f "$ROOT/etc/ts.conf"
		ls "$ROOT"/usr/lib/ts/*.so >/dev/null
		test -f "$ROOT/usr/include/tslib.h"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion tslib)" = "$VER"
		test -x "$ROOT/usr/bin/ts_calibrate"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
