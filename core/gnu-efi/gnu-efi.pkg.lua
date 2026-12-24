local version = ZOI.VERSION or "4.0.4"
local sh = REQUIRE("sh")
local sha512 =
	"4ed273ef8203f1b2fd90855821576523b070236911a26199eec220f1bad34f63759a32b06f11a681e532a2c793339d9e66bcb90e5cde5de02d8842a40c471a06"
-- gnu-efi publishes no signed release tarball, so this is GitHub's archive
-- of the tag, as Arch Linux builds it. The hash matches Arch Linux's
-- sha512sums and Gentoo's Manifest (sys-boot/gnu-efi).

-- As Arch Linux builds it: -Werror dropped, only -O2 for the EFI objects
-- (they run before the system is set up, so no hardening or tuning flags),
-- the linker flags passed straight to ld, nothing stripped. test() checks
-- that upstream's sample applications (built with the library) are EFI
-- applications.

metadata({
	name = "gnu-efi",
	repo = "core",
	version = version,
	revision = "1",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	description = "Develop EFI applications using the GNU toolchain and the EFI development environment",
	website = "https://github.com/ncroxon/gnu-efi",
	git = "https://github.com/ncroxon/gnu-efi",
	-- As Arch Linux lists them (see licenses/).
	license = "BSD-2-Clause AND BSD-2-Clause-Patent AND BSD-3-Clause AND (BSD-2-Clause OR GPL-2.0-or-later) AND GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Nigel Croxon and the gnu-efi contributors",
		website = "https://github.com/ncroxon/gnu-efi",
	},
	-- Static libraries, start-up objects and linker scripts for EFI
	-- images: as Arch Linux (options=(!strip)), nothing is stripped.
	debug = { strip = "none" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "efi", "boot", "development" },
	sources = {
		{
			url = "https://github.com/ncroxon/gnu-efi/archive/refs/tags/" .. version .. ".tar.gz",
			name = "gnu-efi-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- test(): gnu-efi.pc
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
})

local src = "gnu-efi-" .. version

-- Arch Linux's flags: plain -O2, and LDFLAGS (given to ld directly, not
-- through gcc) without the -Wl, prefixes.
local flags = [[
	export CFLAGS="-O2"
	LDFLAGS="${LDFLAGS:-}"
	LDFLAGS="${LDFLAGS//-Wl/}"
	export LDFLAGS="${LDFLAGS//,/ }"
	unset CPPFLAGS CXXFLAGS
	cd "$SRC"
]]

function prepare()
	-- -Werror, as Arch Linux puts it, not even once.
	sh.run([[sed -e 's/-Werror//g' -i "$SRC/Make.defaults"]], { SRC = src })
end

function build()
	sh.run(flags .. [[make PREFIX=/usr]], { SRC = src })
end

function package()
	sh.run(flags .. [[make INSTALLROOT="$ROOT" PREFIX=/usr install]], { SRC = src })
	zlicense(src .. "/licenses")
	zdoc(src .. "/README.md")
	zdoc(src .. "/SECURITY.md")
end

function test()
	-- The headers, libraries, start-up object, linker script and pkg-config
	-- file EFI programs (sbsigntools, efitools) build with, and upstream's
	-- sample applications linked with them: PE images for EFI.
	sh.run(
		[[
		test -f "$ROOT/usr/include/efi/efi.h"
		test -f "$ROOT/usr/include/efi/x86_64/efibind.h"
		test -f "$ROOT/usr/lib/libefi.a"
		test -f "$ROOT/usr/lib/libgnuefi.a"
		test -f "$ROOT/usr/lib/crt0-efi-x86_64.o"
		test -f "$ROOT/usr/lib/elf_x86_64_efi.lds"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" gnu-efi
		n=0
		for app in "$SRC"/x86_64/apps/*.efi; do
			test "$(head -c 2 "$app")" = MZ
			n=$((n + 1))
		done
		test "$n" -gt 0
	]],
		{ SRC = src }
	)
	return true
end
