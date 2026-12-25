local version = ZOI.VERSION or "1.17.0"
local revision = "1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). Upstream publishes no signature (Arch Linux builds GitHub's
-- archive of the tag).
local sha512 =
	"0afe4faa79e54ba2990e8a8a483a10491017597d40d42f56b715236f2970089c7c920c5da11d702aa368b06ebce51e5fe0a1500b00d03630bd4b258a57286ff2"

-- SeaBIOS, the legacy x86 BIOS of QEMU's PC machines, and its VGA BIOSes,
-- built as Arch Linux builds them: one build per configuration in files/
-- (Arch's configurations, which are QEMU's roms/config.*; their hashes
-- match Arch's PKGBUILD), without debug output, installed in
-- /usr/share/qemu where QEMU looks for them. QEMU's own copies of these
-- images are prebuilt, so @core/qemu removes them and uses these.
--
-- SeaBIOS is 16- and 32-bit x86 code built with the host GCC (-m32 and
-- -m16): it builds on x86_64 only. An arm64 build needs an x86 cross GCC,
-- which Zoidberg does not have; the images are the same on every host.

metadata({
	name = "seabios",
	repo = "core",
	version = version,
	revision = revision,
	description = "Open-source legacy BIOS implementation (QEMU's x86 BIOS and VGA BIOSes)",
	website = "https://www.seabios.org/",
	git = "https://github.com/coreboot/seabios",
	-- As Arch Linux.
	license = "LGPL-3.0-only AND (CPL-1.0 OR LGPL-2.0-only) AND GPL-2.0-only AND GPL-2.0-or-later AND LGPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kevin O'Connor and the SeaBIOS contributors",
		website = "https://www.seabios.org/",
	},
	-- Firmware for virtual machines, not programs for this system: nothing
	-- to strip.
	debug = { strip = "none" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "firmware", "bios", "qemu", "virtualization" },
	sources = {
		{
			url = "https://www.seabios.org/downloads/seabios-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acpica",
					"zoi:@core/binutils",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "seabios-" .. version

-- Each configuration in files/, the image it builds (out/...), the name it
-- is installed as and the make target (Arch Linux's list).
local images = {
	{ "config.coreboot", "bios.bin.elf", "bios-coreboot.bin" },
	{ "config.csm", "Csm16.bin", "bios-csm.bin" },
	{ "config.seabios-128k", "bios.bin", "bios.bin" },
	{ "config.seabios-256k", "bios.bin", "bios-256k.bin" },
	{ "config.seabios-microvm", "bios.bin", "bios-microvm.bin" },
	{ "config.vga-ati", "vgabios.bin", "vgabios-ati.bin", "out/vgabios.bin" },
	{ "config.vga-bochs-display", "vgabios.bin", "vgabios-bochs-display.bin", "out/vgabios.bin" },
	{ "config.vga-cirrus", "vgabios.bin", "vgabios-cirrus.bin", "out/vgabios.bin" },
	{ "config.vga-isavga", "vgabios.bin", "vgabios-isavga.bin", "out/vgabios.bin" },
	{ "config.vga-qxl", "vgabios.bin", "vgabios-qxl.bin", "out/vgabios.bin" },
	{ "config.vga-ramfb", "vgabios.bin", "vgabios-ramfb.bin", "out/vgabios.bin" },
	{ "config.vga-stdvga", "vgabios.bin", "vgabios-stdvga.bin", "out/vgabios.bin" },
	{ "config.vga-virtio", "vgabios.bin", "vgabios-virtio.bin", "out/vgabios.bin" },
	{ "config.vga-vmware", "vgabios.bin", "vgabios-vmware.bin", "out/vgabios.bin" },
}

function prepare()
	once.run("prepared", function()
		-- The version string the BIOS prints (as Arch Linux's).
		sh.run([[echo "Parlex $VER-$REV" > "$SRC/.version"]], { SRC = src, VER = version, REV = revision })
	end)
end

function build()
	if SYSTEM.ARCH ~= "amd64" then
		error("seabios: building the x86 BIOS needs an x86 GCC (see the recipe)")
	end
	once.run("built", function()
		for _, image in ipairs(images) do
			-- SeaBIOS chooses its own compiler flags; the distribution's
			-- (for programs of this system) do not apply to firmware. Serial
			-- make, as Arch Linux (!makeflags).
			sh.run(
				[[
				unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS MAKEFLAGS
				mkdir -p output
				make -C "$SRC" clean distclean
				cp "$PKGLUADIR/files/$CONFIG" "$SRC/.config"
				echo "CONFIG_DEBUG_LEVEL=0" >> "$SRC/.config"
				make -C "$SRC" V=1 oldnoconfig
				make -C "$SRC" V=1 EXTRAVERSION="-$REV" PYTHON=python3 $TARGET
				cp "$SRC/out/$OUTPUT" "output/$NAME"
			]],
				{
					SRC = src,
					REV = revision,
					CONFIG = image[1],
					OUTPUT = image[2],
					NAME = image[3],
					TARGET = image[4] or "",
				}
			)
		end
	end)
end

function package()
	sh.run(
		[[
		install -Dm644 output/*.bin -t "$ROOT/usr/share/qemu/"
		install -Dm644 "$SRC/README" -t "$ROOT/usr/share/doc/seabios/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
end

function test()
	-- Every image is there; the BIOS images end in the x86 reset vector (a
	-- far jump, 0xEA, 16 bytes from the end), and the VGA BIOSes are
	-- option ROMs (0x55 0xAA).
	sh.run(
		[[
		for image in $IMAGES; do
			test -s "$ROOT/usr/share/qemu/$image"
		done
		for bios in bios.bin bios-256k.bin; do
			f="$ROOT/usr/share/qemu/$bios"
			test "$(od -An -tx1 -j "$(($(stat -c %s "$f") - 16))" -N1 "$f" | tr -d ' ')" = ea
		done
		for vga in "$ROOT"/usr/share/qemu/vgabios-*.bin; do
			test "$(od -An -tx1 -N2 "$vga" | tr -d ' ')" = 55aa
		done
		strings "$ROOT/usr/share/qemu/bios.bin" | grep -F "$VER"
	]],
		{
			VER = version,
			IMAGES = (function()
				local names = {}
				for _, image in ipairs(images) do
					table.insert(names, image[3])
				end
				return table.concat(names, " ")
			end)(),
		}
	)
	return true
end
