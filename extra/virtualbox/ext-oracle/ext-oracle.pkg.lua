-- Version: always @extra/virtualbox's. VirtualBox only loads an Extension
-- Pack of its own version, so update this recipe together with
-- @extra/virtualbox (and vbox_version in @core/linux).
local version = ZOI.VERSION or "7.2.24"
local sh = REQUIRE("sh")
-- Repackaged upstream binary (Zoidberg guidelines, 3.4) and non-free
-- software (3.5): Oracle's VirtualBox Extension Pack (USB 2.0/3.0 xHCI and
-- EHCI controllers, the VirtualBox Remote Desktop server, disk encryption,
-- NVMe boot, PXE boot ROM for Intel cards, host webcam pass-through) is
-- proprietary, under Oracle's Personal Use and Evaluation License (PUEL),
-- and published only as a binary. Packaged so that USB pass-through and
-- the other features work, as the AUR's virtualbox-ext-oracle does.
--
-- Oracle's Extension Pack for the release, pinned by the sha256 Oracle
-- publishes in the release's SHA256SUMS file (also the AUR's PKGBUILD);
-- nobody publishes a sha512, and Oracle signs nothing.
local sha256 = "2af06b09d5d573488f0eaa07d33ba4de074cd3ac9efbd26546f9c7c7039088e6"
--
-- Local only (zpa = false, zsa = false): the PUEL grants personal and
-- educational use to whoever downloads the Extension Pack from Oracle and
-- forbids redistributing it (section 3), and Arch Linux keeps it in the
-- AUR. CI does not build or publish it; the installing machine downloads it
-- from Oracle and stages it. Installing this package is using the Product
-- under the PUEL (the licence is staged with it): commercial use needs a
-- licence from Oracle.
--
-- Installed as VBoxManage extpack install installs it: the whole archive,
-- unmodified (its ExtPack.manifest lists the digest of every file), in
-- /usr/lib/virtualbox/ExtensionPacks/Oracle_VirtualBox_Extension_Pack.

local pack = "Oracle_VirtualBox_Extension_Pack-" .. version .. ".vbox-extpack"

metadata({
	name = "ext-oracle",
	repo = "extra/virtualbox",
	version = version,
	revision = "1",
	-- Oracle's binaries, byte for byte: the manifest lists their digests.
	debug = { strip = false },
	description = "Oracle VM VirtualBox Extension Pack (USB 2.0/3.0, VRDP, disk encryption, NVMe and PXE boot)",
	website = "https://www.virtualbox.org/wiki/Downloads",
	license = "LicenseRef-Oracle-PUEL",
	-- Not redistributable: no prebuilt archive, no source bundle.
	zpa = false,
	zsa = false,
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Oracle",
		website = "https://www.virtualbox.org/",
	},
	replaces = { "@extra/virtualbox-ext-oracle<=7.2.24" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	zoios = true,
	tags = { "virtualization", "virtualbox", "usb", "rdp", "proprietary" },
	sources = {
		{
			url = "https://download.virtualbox.org/virtualbox/" .. version .. "/" .. pack,
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/gzip",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			-- The same version (see the top).
			"zoi:@extra/virtualbox",
		},
	},
})

local dest = "/usr/lib/virtualbox/ExtensionPacks/Oracle_VirtualBox_Extension_Pack"

function package()
	-- The .vbox-extpack is a gzipped tar archive.
	sh.run(
		[[
		D="$ROOT$DEST"
		install -d "$D"
		tar --no-same-owner -xzf "$PACK" -C "$D"
		# The licence, for zlicense().
		mkdir -p license
		tar --no-same-owner -xzf "$PACK" -C license --wildcards '*ExtPack-license.txt'
	]],
		{ PACK = pack, DEST = dest }
	)
	zlicense("license/ExtPack-license.txt")
end

function test()
	-- The pack is for this version, has its module for this platform and
	-- its manifest, and nothing was left writable by others.
	sh.run(
		[[
		D="$ROOT$DEST"
		grep -q "<Name>Oracle VirtualBox Extension Pack</Name>" "$D/ExtPack.xml"
		grep -q ">$VER<" "$D/ExtPack.xml"
		test -f "$D/ExtPack.manifest"
		test -n "$(find "$D/linux.$ARCH" -name '*.so' | head -1)"
		test -z "$(find "$D" -perm -o+w | head -1)"
	]],
		{ VER = version, DEST = dest, ARCH = SYSTEM.ARCH }
	)
	return true
end
