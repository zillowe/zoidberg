local version = ZOI.VERSION or "9.10"
-- Upstream publishes no source tarball (only prebuilt images and git tags),
-- so this is GitHub's archive of the tag. The hash matches the one Gentoo
-- records for the same archive (sys-apps/memtest86+ Manifest).
local sha512 = "d520a1d50f83eeaad1e4b4cdc0f294b66c66a462a36c8201f19dd8886ceb0a6c855bf882f5b8d9c6e406648824fc06da08c2d896b3aefe25f6d2b4ac7b43b624"

metadata({
	-- Upstream's own spelling of "memtest86+" (its repository and download
	-- names), as a package name and file names without '+', which some
	-- object stores and URL handlers read as a space.
	name = "memtest86plus",
	repo = "core",
	version = version,
	revision = "1",
	description = "Advanced memory diagnostic tool (BIOS and UEFI images)",
	website = "https://www.memtest.org",
	git = "https://github.com/memtest86plus/memtest86plus",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sam Demeulemeester, Martin Whitaker and the Memtest86+ contributors",
		website = "https://www.memtest.org",
	},
	provides = { "memtest86+" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "boot", "efi", "memory", "diagnostics" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/curl",
					-- Upstream requires GCC (clang lacks the computed gotos it
					-- uses).
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/memtest86plus/memtest86plus/archive/refs/tags/v$VER.tar.gz" \
			-o "memtest86plus-$VER.tar.gz"
		echo "$SHA512  memtest86plus-$VER.tar.gz" | sha512sum -c -
		tar -xf "memtest86plus-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- The 64-bit image only. It is one file that boots both ways: from
	-- BIOS through the Linux boot protocol (it carries a bzImage header)
	-- and from UEFI as a PE executable. Arch Linux's 32-bit EFI image (for
	-- IA-32 firmware) needs a 32-bit toolchain Parlex does not build, and
	-- its ISO image is not built either. The image is freestanding and built
	-- with upstream's own flags, which the Makefile sets itself; without a
	-- git checkout it records the commit as "unknown".
	cmd(
		[[
		make -C "memtest86plus-$VER/build/x86_64" GIT=none mt86plus
	]],
		opts
	)
end

function package()
	-- Installed where Arch Linux puts them (memtest86+ for BIOS,
	-- memtest86+-efi for UEFI): the same image under two names in
	-- /boot/memtest86+. A boot loader starts it from there:
	--   Limine:       protocol: linux, path: boot():/memtest86+/memtest.bin
	--                 (BIOS), or protocol: efi,
	--                 path: boot():/memtest86+/memtest86x64.efi (UEFI)
	--   systemd-boot: an entry with `efi /memtest86+/memtest86x64.efi`
	--   GRUB:         `linux /memtest86+/memtest.bin` (BIOS) or
	--                 `chainloader /memtest86+/memtest86x64.efi` (UEFI)
	-- with /boot being the partition the boot loader reads (the ESP on
	-- UEFI systems).
	cmd(
		[[
		img="memtest86plus-$VER/build/x86_64/mt86plus"
		install -Dm644 "$img" "$ROOT/boot/memtest86+/memtest.bin"
		install -Dm644 "$img" "$ROOT/boot/memtest86+/memtest86x64.efi"
	]],
		opts
	)

	local src = "memtest86plus-" .. version
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- Memtest86+ only runs on bare metal or in a VM. This checks that the
	-- image is what boot loaders expect: a PE executable ("MZ", for UEFI)
	-- with a Linux boot header ("HdrS" at offset 0x202, for BIOS).
	cmd(
		[[
		img="$ROOT/boot/memtest86+/memtest86x64.efi"
		test "$(head -c 2 "$img")" = "MZ"
		test "$(dd if="$img" bs=1 skip=514 count=4 2>/dev/null)" = "HdrS"
		cmp "$img" "$ROOT/boot/memtest86+/memtest.bin"
	]],
		opts
	)
	return true
end
