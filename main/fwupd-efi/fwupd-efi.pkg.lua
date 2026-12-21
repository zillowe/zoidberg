local version = ZOI.VERSION or "1.9"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Fedora's
-- sources file (sha512). Arch Linux builds the git tag signed by Richard
-- Hughes or Mario Limonciello, which needs a checkout.
local sha512 =
	"b3bceb465e86939bbeaf931d7f048442f79a457893206704ed8bb65de12ea15a76a32973cb948570260bb0b0ef814b619ede0f16f7bc6bb853dbc0669a8c16ea"
-- The EFI architecture name of the application (fwupdx64.efi, fwupdaa64.efi).
local efi_arch = SYSTEM.ARCH == "amd64" and "x64" or "aa64"

-- The EFI application fwupd's uefi-capsule plugin runs to apply UEFI
-- capsule updates, built with gnu-efi as Arch Linux builds it, with SBAT
-- metadata naming Parlex (as core/systemd's systemd-boot), and without
-- genpeimg (as Arch Linux). The application is unsigned; for Secure Boot,
-- `zoi system secure-boot sign` signs it with the machine's own keys.

metadata({
	name = "fwupd-efi",
	repo = "main",
	version = version,
	revision = "1",
	description = "EFI application used by the uefi-capsule plugin of fwupd",
	website = "https://github.com/fwupd/fwupd-efi",
	git = "https://github.com/fwupd/fwupd-efi",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes, Mario Limonciello and the fwupd contributors",
		website = "https://fwupd.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "efi", "uefi", "firmware", "boot" },
	sources = {
		{
			url = "https://github.com/fwupd/fwupd-efi/releases/download/"
				.. version
				.. "/fwupd-efi-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- test() checks the image with file(1).
					"zoi:@core/file",
					"zoi:@core/gcc",
					"zoi:@core/gnu-efi",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/pefile",
				},
			},
		},
	},
})

local src = "fwupd-efi-" .. version

function build()
	meson.setup(src, "build", {
		"-Defi_sbat_distro_id=parlex",
		"-Defi_sbat_distro_summary=Parlex Linux",
		"-Defi_sbat_distro_pkgname=fwupd-efi",
		"-Defi_sbat_distro_version=" .. version,
		"-Defi_sbat_distro_url=https://gitlab.com/zillowe/zillwen/zusty/zoidberg",
		"-Dgenpeimg=disabled",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- A PE image of the right architecture, with Parlex's SBAT entry.
	sh.run(
		[[
		app="$ROOT/usr/lib/fwupd/efi/fwupd$EFIARCH.efi"
		test -s "$app"
		file "$app" | grep -q 'PE32+'
		python3 -c 'import pefile, sys
pe = pefile.PE(sys.argv[1])
sbat = [s for s in pe.sections if s.Name.rstrip(b"\0") == b".sbat"]
assert sbat and b"parlex" in sbat[0].get_data(), "no Parlex SBAT entry"' "$app"
		test -f "$ROOT/usr/lib/pkgconfig/fwupd-efi.pc"
	]],
		{ EFIARCH = efi_arch }
	)
	return true
end
