local version = ZOI.VERSION or "1.8.4"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file,
-- Alpine Linux's APKBUILD and Gentoo's Manifest (sha512), and the tarball
-- is checked against its signature with the key Arch Linux lists (Ludovic
-- Rousseau; the committed copy is @core/pcsclite's).
local sha512 =
	"e4110ebc6a4cbb904ba957a76cb9e9967580882f1803faf3f8cdb16a88aa278617dfd2d40831f9596faebf12c2e9f6d82564766cb5ac8091577ae50176b70e3b"
local signing_key = "F5E11B9FFE911146F41D953D78A1B4DFE8F9C57E"

-- The generic USB CCID (Chip/Smart Card Interface Devices) and ICCD
-- driver for pcsc-lite (@core/pcsclite): almost every USB smart card
-- reader and token (YubiKey, Nitrokey, card readers built into laptops).
-- Built as Arch Linux builds it: the class driver entry in Info.plist,
-- the serial GemPC Twin driver (libccidtwin, with its reader.conf.d
-- file), and the udev rule that gives pcscd access to readers.

metadata({
	name = "ccid",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A generic USB Chip/Smart Card Interface Devices driver",
	website = "https://ccid.apdu.fr",
	git = "https://salsa.debian.org/rousseau/CCID",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ludovic Rousseau",
		website = "https://ccid.apdu.fr",
	},
	backup = { "${usrroot}/etc/reader.conf.d/libccidtwin" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "pcsc-lite-ccid", pacman = "ccid", apt = "libccid" },
	},
	tags = { "c", "driver", "smartcard", "usb" },
	sources = {
		{
			url = "https://ccid.apdu.fr/files/ccid-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libusb",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pcsclite",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libusb",
			"zoi:@core/pcsclite",
			"zoi:@core/zlib",
		},
	},
})

local src = "ccid-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dclass=true", "-Dserial=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	sh.run(
		[[install -Dm644 "$SRC/src/92_pcscd_ccid.rules" "$ROOT/usr/lib/udev/rules.d/92_pcscd_ccid.rules"]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream has no tests that run without a reader: the staged USB
	-- bundle (its Info.plist lists the readers and the class driver
	-- entry), the serial driver with its reader.conf.d file, the udev
	-- rule, and the driver library's pcsc-lite entry points.
	sh.run([[
		d="$ROOT/usr/lib/pcsc/drivers"
		so="$(find "$d" -path '*ifd-ccid.bundle/Contents/Linux/libccid.so*' | head -n 1)"
		test -n "$so"
		plist="$(find "$d" -path '*ifd-ccid.bundle/Contents/Info.plist' | head -n 1)"
		grep -q 'ifdVendorID' "$plist"
		grep -q 'CCIDCLASSDRIVER' "$plist"
		nm -D "$so" | grep -q ' T IFDHCreateChannelByName'
		find "$d" -name 'libccidtwin.so*' | grep -q .
		test -f "$ROOT/etc/reader.conf.d/libccidtwin"
		test -f "$ROOT/usr/lib/udev/rules.d/92_pcscd_ccid.rules"
	]])
	return true
end
