local version = ZOI.VERSION or "1.38.0"
-- Zoi's release tarball (the same one @core/zoi builds), from the signed
-- SHA512SUMS below. Zoi's releases do not ship the graphical installer:
-- it is built here, from Zoi's source.
-- TODO: 1.38.0 is the first release with the finished graphical installer;
-- once it is published, take both hashes from its signed SHA512SUMS and
-- replace the placeholders; until then the build stops at the hash check.
local sha512 = "bc60e28d5233e7857f6ba083506be02ed513a05042c5fa679b96045b20316e465bf2705e26a26be80865d8b4e63e17c37c3339af385cd74ebe38283ece77b939"
local sums_sha512 = "11574e2ffec187e392a06a5d7e9089dba1437922b3ee4c986311c2bce6599f8b72134af81dca95a73f87bba3f4c0d06a5e7e60824c5ebfe2083034763bd8e153"
local release = "https://gitlab.com/zillowe/zillwen/zusty/zoi/-/releases/Prod-Release-" .. version .. "/downloads"
-- Zillowe release signing keys, as @core/zoi checks them: the OpenPGP key
-- (https://zillowe.pages.dev/keys/zillowe-main.asc) and its post-quantum
-- counterpart (https://zillowe.pages.dev/keys/zillowe-main-pq.asc).
local signing_key = "B2DF6A70FAEBAF2F43D9D68B79590A44041642E9"
local signing_key_pq = "5D76A82B994A5F0E10F60060849CE790105F6CD2B3BAF6CF38BACBBDB4ED0128"

local src = "zoi-" .. version
local data = src .. "/crates/installer-gui/data/"

metadata({
	name = "zoios-installer-gui",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Graphical installer of ZoiOS live systems such as Parlex Linux",
	website = "https://zillowe.qzz.io/zds/zoi",
	git = "https://gitlab.com/zillowe/zillwen/zusty/zoi.git",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	bins = { "zoios-installer-gui", "zoios-installer-gui-launch" },
	types = { "source" },
	scope = "system",
	scopes = { "system" },
	zoios = true,
	platforms = { "linux-amd64" },
	ci = {
		-- A release build of Zoi's installer library and GPUI.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	tags = { "zillowe", "installer", "zoios", "parlex", "gui" },
	sources = {
		{
			url = release .. "/" .. src .. ".tar.gz",
			sha512 = sha512,
			-- Kept, to check it against the signed checksums in prepare().
			keep = true,
		},
		{
			url = release .. "/SHA512SUMS",
			sha512 = sums_sha512,
			sig = { ".asc", ".sig.pq" },
			keys = { signing_key, signing_key_pq },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/llvm:clang",
					"zoi:@core/curl",
					"zoi:@core/just",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					-- GPUI's windowing, keyboard and font libraries.
					"zoi:@core/wayland",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
				},
			},
		},
	},
	runtime = {
		required = {
			-- It installs through zoios-installer's library, which runs zoi
			-- and the partitioning and filesystem tools that sub-package
			-- pulls in.
			"zoi:@core/zoi:installer",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/wayland",
			"zoi:@core/libxkbcommon",
			"zoi:@core/libxkbcommon:x11",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/fontconfig",
			"zoi:@core/freetype2",
			-- GPUI draws with Vulkan, loading the driver at run time.
			"zoi:@core/vulkan-icd-loader",
			-- cfdisk, for partitioning by hand.
			"zoi:@core/util-linux",
		},
		optional = {
			"zoi:@main/mesa:Vulkan drivers (lavapipe in virtual machines)",
			"zoi:@main/fonts/zeno:the interface's typeface",
			"zoi:@core/sudo:starting it as root without a prompt (live systems)",
			"zoi:@core/polkit:starting it as root through the desktop's polkit agent",
		},
	},
})

function prepare()
	-- The pinned tarball is also the one the signed checksums list.
	cmd(
		[[
		grep -E "^[0-9a-f]{128}  (\./)?zoi-$VER\.tar\.gz$" SHA512SUMS \
			| sed "s|  \./|  |" | sha512sum --check -
		rm "zoi-$VER.tar.gz"
	]],
		{ check = true, env = { VER = version } }
	)
end

function build()
	cmd(
		[[
		cd "zoi-$VER"
		./configure --prefix=/usr --with-bin=zoios-installer-gui
		just build
		just man
		# The desktop entry, named after the distribution and with its logo
		# (@core/filesystem's /usr/share/pixmaps/parlex-logo.svg).
		sed -e 's/@DISTRO_NAME@/Parlex Linux/' -e 's/@ICON@/parlex-logo/' \
			crates/installer-gui/data/org.zillowe.ZoiosInstaller.desktop.in \
			>org.zillowe.ZoiosInstaller.desktop
	]],
		{ check = true, env = { VER = version } }
	)
end

function package()
	zcp(src .. "/target/release/zoios-installer-gui", "${usrroot}/usr/bin/zoios-installer-gui")
	zcp(data .. "zoios-installer-gui-launch", "${usrroot}/usr/bin/zoios-installer-gui-launch")
	zcp(
		src .. "/org.zillowe.ZoiosInstaller.desktop",
		"${usrroot}/usr/share/applications/org.zillowe.ZoiosInstaller.desktop"
	)
	zcp(
		data .. "org.zillowe.ZoiosInstaller.metainfo.xml",
		"${usrroot}/usr/share/metainfo/org.zillowe.ZoiosInstaller.metainfo.xml"
	)
	zman(src .. "/dist/man/zoios-installer-gui.8")
	zlicense(src .. "/LICENSE")
end

function test()
	cmd(
		[[
		test -x "$ROOT/usr/bin/zoios-installer-gui"
		test -x "$ROOT/usr/bin/zoios-installer-gui-launch"
		"$ROOT/usr/bin/zoios-installer-gui" --version
		d="$ROOT/usr/share/applications/org.zillowe.ZoiosInstaller.desktop"
		grep -qx 'Name=Install Parlex Linux' "$d"
		! grep -q '@' "$d"
	]],
		{ check = true }
	)
	return true
end
