local version = ZOI.VERSION or "39"
local sh = REQUIRE("sh")
local sha512 =
	"04493c30efbfc2773abac9a3dd93aa13403c05e29e3bfc72877d2054930811fae99119aadcb1729b6ca85abf5a24db786ea0c27c16d5458ef1b19e74696f5ff7"
-- efivar publishes no release tarball (only signed git tags, by Peter Jones
-- B00B48BC731AA8840FED9FB0EED266B70F4FEF10 as in Arch Linux's
-- validpgpkeys), so this is GitHub's archive of the tag. The hash matches
-- the one Gentoo records for the same archive (sys-libs/efivar Manifest).

-- As Arch Linux builds it (without -Werror), with upstream's tests as Arch
-- runs them, which make GRUB environment blocks with grub-editenv, and, on
-- x86_64, Rocky Linux's ABI check (`make abicheck`: abidiff, from
-- @core/libabigail, against the ABI dumps upstream ships).

metadata({
	name = "efivar",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Tools and libraries to work with EFI variables",
	website = "https://github.com/rhboot/efivar",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peter Jones and others",
		website = "https://github.com/rhboot/efivar",
	},
	bins = { "efisecdb", "efivar" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libefiboot.so.1", "libefisec.so.1", "libefivar.so.1" },
		hints = { dnf = "efivar-libs", pacman = "efivar" },
	},
	tags = { "c", "library", "cli", "efi", "boot" },
	sources = {
		{
			url = "https://github.com/rhboot/efivar/archive/refs/tags/" .. version .. ".tar.gz",
			name = "efivar-" .. version .. ".tar.gz",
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
					-- grub-editenv, for the tests
					"zoi:@core/grub",
					-- abidiff, for the ABI check
					"zoi:@core/libabigail",
					"zoi:@core/make",
					"zoi:@core/mandoc",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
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

local src = "efivar-" .. version

function build()
	-- ERRORS='' drops -Werror, as Arch Linux does.
	sh.run([[make -C "$SRC" ERRORS='' all]], { SRC = src })
end

function package()
	sh.run(
		[[
		make -C "$SRC" -j1 V=1 DESTDIR="$ROOT/" \
			libdir=/usr/lib/ \
			bindir=/usr/bin/ \
			mandir=/usr/share/man/ \
			includedir=/usr/include/ \
			install
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README.md")
	zdoc(src .. "/TODO")
end

function test()
	-- Upstream's tests, as Arch Linux runs them (variables exported and
	-- imported in efivar's and dmpstore's formats, EFI signature lists
	-- edited); then the staged efivar decodes a GUID it knows.
	sh.run([[make -C "$SRC" GRUB_PREFIX=grub test -k -j1]], { SRC = src })
	-- The libraries' ABI against upstream's dumps, as Rocky Linux checks
	-- it: the dumps are x86_64's.
	if SYSTEM.ARCH == "amd64" then
		-- glibc's own FILE has changed since the dumps were made. The
		-- others are anonymous structs that the dumps name after their
		-- typedefs and today's compiler does not, as upstream's abignore
		-- has it for efi_guid_t; their sizes are checked here instead.
		sh.run(
			[[
			cat >> "$SRC/src/abignore" <<'EOF'

[suppress_type]
  name = _IO_FILE
  type_kind = struct

[suppress_type]
  name_regexp = ^efi_(time|cert_x509_sha(256|384|512))_t$
  type_kind = struct
EOF
			make -C "$SRC" ERRORS='' abicheck
			cat > abi-sizes.c <<'EOF'
#include <efivar/efisec.h>
_Static_assert(sizeof(efi_time_t) == 16, "efi_time_t");
_Static_assert(sizeof(efi_cert_x509_sha256_t) == 48, "sha256");
_Static_assert(sizeof(efi_cert_x509_sha384_t) == 64, "sha384");
_Static_assert(sizeof(efi_cert_x509_sha512_t) == 80, "sha512");
EOF
			cc -fsyntax-only -I"$ROOT/usr/include" -I"$ROOT/usr/include/efivar" abi-sizes.c
		]],
			{ SRC = src }
		)
	end
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/efivar" --version
		"$ROOT/usr/bin/efivar" -L | grep -qi '8be4df61-93ca-11d2-aa0d-00e098032b8c'
		test -f "$ROOT/usr/include/efivar/efivar.h"
	]])
	return true
end
