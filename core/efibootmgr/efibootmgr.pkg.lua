local version = ZOI.VERSION or "18"
local sh = REQUIRE("sh")
local sha512 =
	"59112a3da3bad782ae893e1390f5a371474392f9779a2769a9d56335760b611b5330fe57b46e8d858d237786230162a0947261769c02c960549be6c1f6a5f4a6"
-- Upstream signs its git tags but not the release tarball. Its contents were
-- checked to be identical to the tag archive (verified against Gentoo's
-- Manifest), apart from the generated efibootmgr.spec.

-- As Arch Linux builds it, with Parlex's EFI directory name (EFIDIR, the
-- default loader path's \EFI\<name>). Upstream has no test suite, and
-- efibootmgr needs EFI variables to run.

metadata({
	name = "efibootmgr",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Linux user-space application to modify the EFI Boot Manager",
	website = "https://github.com/rhboot/efibootmgr",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peter Jones and others",
		website = "https://github.com/rhboot/efibootmgr",
	},
	bins = {
		"efibootdump",
		"efibootmgr",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "efibootmgr" },
		hints = { dnf = "efibootmgr", pacman = "efibootmgr" },
	},
	tags = { "c", "cli", "efi", "boot" },
	sources = {
		{
			url = "https://github.com/rhboot/efibootmgr/releases/download/" .. version .. "/efibootmgr-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/efivar",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/popt",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/efivar",
			"zoi:@core/glibc",
			"zoi:@core/popt",
		},
	},
})

local src = "efibootmgr-" .. version

function build()
	sh.run(
		[[make -C "$SRC" -j"$(nproc)" libdir=/usr/lib sbindir=/usr/bin EFIDIR=parlex]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[make -C "$SRC" DESTDIR="$ROOT" libdir=/usr/lib sbindir=/usr/bin EFIDIR=parlex install]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/README")
	zdoc(src .. "/README.md")
	zdoc(src .. "/TODO")
end

function test()
	-- efibootmgr needs EFI variables to run: its version, its EFI
	-- directory built in, and its manual pages.
	sh.run(
		[[
		b="$ROOT/usr/bin/efibootmgr"
		"$b" --version | grep -F "version $VER"
		strings "$b" | grep -qF '\EFI\parlex\grub.efi'
		test -f "$ROOT/usr/share/man/man8/efibootmgr.8"
		test -x "$ROOT/usr/bin/efibootdump"
	]],
		{ VER = version }
	)
	return true
end
