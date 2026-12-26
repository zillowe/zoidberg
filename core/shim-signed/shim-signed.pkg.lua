local version = ZOI.VERSION or "16.1"
local sh = REQUIRE("sh")
-- Debian's packages of this release: shim-signed (the shim with Microsoft's
-- signatures) and shim-helpers-amd64-signed (MokManager, with Debian's).
local shim_deb = "shim-signed_1.51+16.1-2_amd64.deb"
local helpers_deb = "shim-helpers-amd64-signed_1+16.1+2_amd64.deb"
local pool = "https://deb.debian.org/debian/pool/main/s/"

-- shim is the first program UEFI Secure Boot starts on a machine with the
-- manufacturer's keys: Microsoft signs it, and it then starts what is signed
-- by its own certificate or by one the machine's owner enrolled with
-- MokManager. Only a signed binary is of any use, and Microsoft signs one per
-- distribution after a review, so this is Debian's, byte for byte (16.1-2,
-- signed with Microsoft's 2011 and 2023 certificates). mkparlex puts it on
-- the live ISOs. Building shim here would give a binary no PC starts.

metadata({
	name = "shim-signed",
	repo = "core",
	version = version,
	revision = "1",
	-- Stripping would break the signatures.
	debug = { strip = false },
	description = "First-stage UEFI Secure Boot loader signed by Microsoft (Debian's build)",
	website = "https://github.com/rhboot/shim",
	git = "https://github.com/rhboot/shim",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The shim contributors",
		website = "https://github.com/rhboot/shim",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	zoios = true,
	tags = { "efi", "secure-boot", "boot", "bootloader" },
	sources = {
		{
			url = pool .. "shim-signed/" .. shim_deb,
			sha512 = "1c188d67a63815fa0538a5e928a42b3d73a54185ac63fd6200b637e93545be714e32a2d7e808b3932581047fbe5f5be1d7bec69eedc06c651ebbb67cca5651d6",
			extract = false,
		},
		{
			url = pool .. "shim-helpers-amd64-signed/" .. helpers_deb,
			sha512 = "354d703335a3b02184b8919ddab0270446c10444d61000981bb54b8c46998c533ac126a2d87e46f2288f3083af5b759aadae1f04fa425bd743c6af69efbcf3ce",
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/coreutils",
					"zoi:@core/grep",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		optional = {
			"zoi:@core/mokutil: enroll a key from the running system",
		},
	},
})

function prepare()
	sh.run(
		[[
		for deb in "$SHIM" "$HELPERS"; do
			rm -rf debx && mkdir -p debx debroot
			(cd debx && ar x "../$deb" && tar -C ../debroot -xf data.tar.xz)
		done
		rm -rf debx
	]],
		{ SHIM = shim_deb, HELPERS = helpers_deb }
	)
end

function package()
	-- Beside each other, under the names shim looks for.
	sh.run([[
		for f in shimx64 mmx64; do
			install -Dm644 "debroot/usr/lib/shim/$f.efi.signed" "$ROOT/usr/share/shim-signed/$f.efi"
		done
	]])
	zlicense("debroot/usr/share/doc/shim-signed/copyright")
end

function test()
	-- Both are EFI programs of this shim release with a signature (the
	-- certificate names are in it).
	sh.run([[
		d="$ROOT/usr/share/shim-signed"
		for f in shimx64 mmx64; do
			test "$(head -c 2 "$d/$f.efi")" = MZ
			grep -aq '^shim,4,UEFI shim,shim,1,' "$d/$f.efi"
		done
		grep -aq 'Microsoft Corporation UEFI CA 2011' "$d/shimx64.efi"
		grep -aq 'Microsoft UEFI CA 2023' "$d/shimx64.efi"
		grep -aq 'Debian Secure Boot CA' "$d/mmx64.efi"
	]])
	return true
end
