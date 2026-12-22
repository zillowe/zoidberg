local version = ZOI.VERSION or "2.8.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file (sha512),
-- and the release is also checked against its signature. 2.8.2 is signed by
-- Victor Toso (Arch Linux, still on 2.8.1, lists Jakub Jelen's keys, which
-- signed the earlier releases; his first key has expired).
local sha512 =
	"535d1fbdfac8ca14261486c192ecb74cd31a6e7d0ef843d2a1a6a56960538107b346f632103478c17081752a6994decfed5fca835d84c08e7c01a8aeefd27075"

-- Common Access Card (smart card) emulation for SPICE and QEMU, as Arch
-- Linux builds libcacard: NSS for the virtual cards and PC/SC pass-through
-- (pcsc-lite), with upstream's tests. Split into main (the library) and dev
-- (headers, .so link and pkg-config file).

local sources = {
	{
		url = "https://www.spice-space.org/download/libcacard/libcacard-" .. version .. ".tar.xz",
		sha512 = sha512,
		sig = ".sig",
		keys = { "206D3B352F566F3B0E6572E997D9123DE37A484F" },
	},
}

metadata({
	name = "libcacard",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Common Access Card (CAC) emulation library",
	website = "https://gitlab.freedesktop.org/spice/libcacard",
	git = "https://gitlab.freedesktop.org/spice/libcacard",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Robert Relyea, Jakub Jelen and the libcacard contributors",
		website = "https://gitlab.freedesktop.org/spice/libcacard",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libcacard.so" },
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
			libs = { "libcacard.so.0" },
			hints = { dnf = "libcacard", pacman = "libcacard", apt = "libcacard0" },
		},
	},
	tags = { "c", "library", "smartcard", "spice" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/pcsclite",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	test = {
		required = {
			-- certutil, which the tests use to make their NSS database.
			"zoi:@core/nss",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/pcsclite",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/nss",
					"zoi:@main/libcacard",
				},
			},
		},
	},
})

local src = "libcacard-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libcacard.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dpcsc=enabled" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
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
		-- Upstream's tests (as Arch Linux's check()), then the staged library.
		main = [[
			meson test -C build --print-errorlogs
			readelf -d "$ROOT/usr/lib/libcacard.so.0" | grep -q 'libnss3'
			readelf -d "$ROOT/usr/lib/libcacard.so.0" | grep -q 'libpcsclite'
		]],
		dev = [[
			test -f "$ROOT/usr/include/cacard/libcacard.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libcacard)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
