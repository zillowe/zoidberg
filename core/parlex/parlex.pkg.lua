local version = ZOI.VERSION or "2026.11"

metadata({
	name = "parlex",
	repo = "core",
	version = version,
	revision = "13",
	description = "Package set for a bootable Parlex Linux installation",
	website = "https://zillowe.qzz.io/docs/parlex/linux",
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
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	type = "collection",
	types = { "source" },
	zoios = true,
	-- main: the package set. fastfetch: Parlex's logo and fastfetch's
	-- system-wide default config, kept out of the fastfetch package so it
	-- stays as upstream ships it (fastfetch lists this as optional).
	sub_packages = { "main", "fastfetch" },
	main_subs = { "main" },
	-- Nothing works without it, so Zoi asks for --remove-protected.
	sub_protected = { main = true },
	sub_backup = {
		fastfetch = { "${usrroot}/etc/xdg/fastfetch/config.jsonc" },
	},
	tags = { "meta", "parlex", "distribution" },
})

dependencies({
	runtime = {
		-- Top-level dependencies would apply to every sub-package.
		sub_packages = {
			main = {
				required = {
					-- Minimal userland
					"zoi:@core/base",
					-- Kernel (the hardened one instead, when it was chosen)
					"(zoi:@core/linux unless zoi:@core/linux/hardened)",
					-- Fixes for the running kernel until the next reboot
					"zoi:@core/linux/livepatch",
					-- Booting
					"zoi:@core/dracut",
					"zoi:@core/grub",
					-- Init
					"zoi:@core/systemd",
					-- /usr/bin/init (the kernel's default init), halt, poweroff,
					-- reboot and shutdown, as Arch's base pulls systemd-sysvcompat.
					"zoi:@core/systemd:sysvcompat",
					-- Privilege escalation
					"zoi:@core/sudo",
					-- Zoi daemon
					"zoi:@core/zoi:zoid",
					-- Manual pages (man-db, groff)
					"zoi:@core/base:docs",
					-- hostname, ftp, telnet
					"zoi:@core/inetutils",
					-- A full editor next to vi
					"zoi:@core/vim",
					-- One policy for TLS, SSH and Kerberos, as Fedora
					-- (update-crypto-policies)
					"zoi:@core/crypto-policies",
					-- ssh client and server (the server is not enabled)
					"zoi:@core/openssh",
					-- mkfs.vfat, for EFI system partitions
					"zoi:@core/dosfstools",
				},
				-- Firmware depends on the hardware, so the user picks it (Zoi prompts
				-- for optional dependencies). A virtual machine needs none; real
				-- hardware usually needs its vendors' firmware, or the default set.
				optional = {
					"zoi:@core/linux/firmware:main:the default set (all common vendors)",
					"zoi:@core/linux/firmware:amd_ucode:AMD CPU microcode",
					"zoi:@core/linux/firmware:intel:firmware for Intel Wi-Fi, Bluetooth, GPUs and CPU-integrated devices",
					"zoi:@core/linux/firmware:amdgpu:firmware for AMD Radeon GPUs (amdgpu driver)",
					"zoi:@core/linux/firmware:radeon:firmware for older AMD/ATI GPUs (radeon driver)",
					"zoi:@core/linux/firmware:nvidia:firmware for NVIDIA GPUs (nouveau, nova)",
					"zoi:@core/linux/firmware:realtek:firmware for Realtek network, Wi-Fi and Bluetooth",
					"zoi:@core/linux/firmware:atheros:firmware for Qualcomm Atheros Wi-Fi and Bluetooth",
					"zoi:@core/linux/firmware:broadcom:firmware for Broadcom and Cypress network adapters",
					"zoi:@core/linux/firmware:mediatek:firmware for MediaTek and Ralink Wi-Fi and Bluetooth",
					"zoi:@core/linux/firmware:amd:firmware for non-GPU AMD devices (NPU, TEE)",
					"zoi:@core/linux/firmware:cirrus:firmware for Cirrus Logic audio",
					"zoi:@core/linux/firmware:ti:firmware for Texas Instruments audio and connectivity",
					"zoi:@core/linux/firmware:other:firmware for other devices",
					"zoi:@core/linux/firmware:marvell:firmware for Marvell devices",
					"zoi:@core/linux/firmware:qcom:firmware for Qualcomm SoCs",
					"zoi:@core/linux/firmware:qlogic:firmware for QLogic adapters",
					"zoi:@core/linux/firmware:mellanox:firmware for Mellanox Spectrum switches",
					"zoi:@core/linux/firmware:nfp:firmware for Netronome Flow Processors",
					"zoi:@core/linux/firmware:liquidio:firmware for Cavium LiquidIO adapters",
				},
			},
		},
	},
})

function prepare()
	-- Meta-package / collection definition
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub ~= "fastfetch" then
		-- main is the package set: its dependencies are the content.
		return
	end
	-- fastfetch reads the system-wide config from /etc/xdg/fastfetch/ when a
	-- user has none, and finds the logo in /usr/share/fastfetch/logos/.
	-- parlex.txt uses block characters (the default), parlex-ascii.txt
	-- plain ASCII; "source" in the config chooses.
	cmd(
		[[
		install -Dm644 "$PKGLUADIR/files/parlex.txt" \
			"$ROOT/usr/share/fastfetch/logos/parlex.txt"
		install -Dm644 "$PKGLUADIR/files/parlex-ascii.txt" \
			"$ROOT/usr/share/fastfetch/logos/parlex-ascii.txt"
		install -Dm644 "$PKGLUADIR/files/config.jsonc" \
			"$ROOT/etc/xdg/fastfetch/config.jsonc"
	]],
		{ check = true }
	)
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "fastfetch" then
		cmd(
			[[
			test -s "$ROOT/usr/share/fastfetch/logos/parlex.txt"
			test -s "$ROOT/etc/xdg/fastfetch/config.jsonc"
		]],
			{ check = true }
		)
	end
	return true
end
