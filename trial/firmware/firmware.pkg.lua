local version = ZOI.VERSION or "20261224"
local sh = REQUIRE("sh")
local sha512 = "b27c3b8f1e20e782273756cb1b102aa350497095863217470c77ceb800e752ec80c2c8857793c48cd47e85f972a93b599f900deef45b6b15f3a17daeef8679e3"
-- Release signing key (Josh Boyer), from kernel.org's pgpkeys repository
-- (keys/A31B6BD72486CFD6.asc), listed in Arch Linux's validpgpkeys.
local signing_key = "4CDE8575E547BF835FE15807A31B6BD72486CFD6"
-- As Arch Linux, two files of 20261224 stay at their 20261124 version: with
-- the new ones, Wi-Fi with Qualcomm's WCN6855 does not start on some laptops
-- (https://gitlab.archlinux.org/archlinux/packaging/packages/linux-firmware/-/work_items/59),
-- and Intel Panther Lake hangs when it restarts or shuts down
-- (https://gitlab.freedesktop.org/drm/xe/kernel/-/work_items/10013). From
-- upstream's repository at that tag, the same as in its signed tarball.
-- prepare() also fixes one link, as upstream did after the release. For a new
-- version, see first whether these are still needed.
local kept_tag = "20261124"
local kept = {
	{
		file = "ath11k/WCN6855/hw2.0/amss.bin",
		sha512 = "6fc67af73f5a03c7dc1a7234cf4bf377de36dad644c5cad4056726f649006650259efc94b07808e15f4840e646fe6cd5bb6903ecaed3889e2c4569ff37e55dec",
	},
	{
		file = "i915/xe3lpd_dmc.bin",
		sha512 = "ecd6c110e076c9f0f69d16a459eefd89f3150f4f8aa0d13f42113406c71031c5d35f6b994d492cc57d6c3728bc7902bb7845af96e0c91c3579cc64be69edfc7e",
	},
}

local firmware_sources = {
	{
		url = {
			"https://cdn.kernel.org/pub/linux/kernel/firmware/linux-firmware-" .. version .. ".tar.xz",
			"https://mirrors.edge.kernel.org/pub/linux/kernel/firmware/linux-firmware-" .. version .. ".tar.xz",
			"https://www.kernel.org/pub/linux/kernel/firmware/linux-firmware-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
		sig = {
			"https://cdn.kernel.org/pub/linux/kernel/firmware/linux-firmware-" .. version .. ".tar.sign",
			"https://mirrors.edge.kernel.org/pub/linux/kernel/firmware/linux-firmware-" .. version .. ".tar.sign",
			"https://www.kernel.org/pub/linux/kernel/firmware/linux-firmware-" .. version .. ".tar.sign",
		},
		sig_decompressed = true,
		keys = { signing_key },
	},
}
for _, source in ipairs(kept) do
	table.insert(firmware_sources, {
		url = "https://gitlab.com/kernel-firmware/linux-firmware/-/raw/" .. kept_tag .. "/" .. source.file,
		sha512 = source.sha512,
		extract = false,
	})
end

metadata({
	name = "firmware",
	repo = "core/linux",
	version = version,
	revision = "1",
	-- Firmware blobs can be ELF files for other processors (DSPs, Wi-Fi and
	-- GPU microcontrollers) and must reach the device byte-for-byte.
	debug = { strip = "none" },
	description = "Firmware files for Linux",
	website = "https://gitlab.com/kernel-firmware/linux-firmware",
	-- As Arch Linux: each file's license is named in WHENCE.
	license = "LicenseRef-WHENCE",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kernel Firmware Contributors",
		website = "https://gitlab.com/kernel-firmware/linux-firmware",
	},
	-- Split by vendor as Arch Linux does: `main` is the default set (it
	-- installs nothing itself and depends on the vendor sub-packages), so a
	-- system can install only the firmware its hardware needs.
	sub_packages = {
		"main",
		"whence",
		"other",
		"amd_ucode",
		"amd",
		"amdgpu",
		"atheros",
		"broadcom",
		"cirrus",
		"intel",
		"liquidio",
		"marvell",
		"mediatek",
		"mellanox",
		"nfp",
		"nvidia",
		"qcom",
		"qlogic",
		"radeon",
		"realtek",
		"ti",
	},
	main_subs = { "main" },
	replaces = { "@core/linux-firmware<=20261124" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	zsa = false,
	tags = { "firmware", "linux", "kernel" },
	sources = firmware_sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/libarchive",
					"zoi:@core/make",
					"zoi:@core/parallel",
					"zoi:@core/rdfind",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/linux/firmware:amd",
					"zoi:@core/linux/firmware:amdgpu",
					"zoi:@core/linux/firmware:atheros",
					"zoi:@core/linux/firmware:broadcom",
					"zoi:@core/linux/firmware:cirrus",
					"zoi:@core/linux/firmware:intel",
					"zoi:@core/linux/firmware:mediatek",
					"zoi:@core/linux/firmware:nvidia",
					"zoi:@core/linux/firmware:other",
					"zoi:@core/linux/firmware:radeon",
					"zoi:@core/linux/firmware:realtek",
					"zoi:@core/linux/firmware:ti",
				},
				optional = {
					"zoi:@core/linux/firmware:liquidio:firmware for Cavium LiquidIO server adapters",
					"zoi:@core/linux/firmware:marvell:firmware for Marvell devices",
					"zoi:@core/linux/firmware:mellanox:firmware for Mellanox Spectrum switches",
					"zoi:@core/linux/firmware:nfp:firmware for Netronome Flow Processors",
					"zoi:@core/linux/firmware:qcom:firmware for Qualcomm SoCs",
					"zoi:@core/linux/firmware:qlogic:firmware for QLogic devices",
				},
			},
			other = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			amd = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			amdgpu = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			atheros = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			broadcom = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			cirrus = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			intel = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			liquidio = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			marvell = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			mediatek = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			mellanox = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			nfp = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			nvidia = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			qcom = {
				required = {
					-- As Arch Linux: some of its files are links to these.
					"zoi:@core/linux/firmware:atheros",
					"zoi:@core/linux/firmware:whence",
				},
			},
			qlogic = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			radeon = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			realtek = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
			ti = {
				required = { "zoi:@core/linux/firmware:whence" },
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- prepare() runs again for every sub-package in the same build
	-- directory; download, verify and unpack the tarball only once.
	if UTILS.FS.exists(BUILD_DIR .. "/linux-firmware-" .. version .. "/.zoi-prepared") then
		return
	end
	cmd(
		[[
		cp amss.bin "linux-firmware-$VER/ath11k/WCN6855/hw2.0/amss.bin"
		cp xe3lpd_dmc.bin "linux-firmware-$VER/i915/xe3lpd_dmc.bin"
		# The link is in amd/, next to its target, and WHENCE names the
		# versions of the two files above.
		sed -i -e 's,^Link: amd_sev_fam1ah_model1xh.sbin -> amd/,Link: amd/amd_sev_fam1ah_model1xh.sbin -> ,' \
			-e '/^File: i915\/xe3lpd_dmc.bin$/,/^$/s/release 38 for/release 36 for/' \
			-e '/^File: ath11k\/WCN6855\/hw2.0\/m3.bin$/,/^File:/s/3\.6510\.45$/3.6510.41/' \
			"linux-firmware-$VER/WHENCE"
		grep -qx 'Link: amd/amd_sev_fam1ah_model1xh.sbin -> amd_sev_fam1ah_model0xh.sbin' "linux-firmware-$VER/WHENCE"
		touch "linux-firmware-$VER/.zoi-prepared"
	]],
		opts
	)
end

-- Which firmware goes to which vendor sub-package: Arch Linux's split
-- (patterns relative to /usr/lib/firmware). Whatever no pattern matches
-- belongs to `other`.
local split = {
	amd_ucode = "amd-ucode",
	amd = "amd amdnpu amdtee",
	amdgpu = "amdgpu",
	atheros = "ar[0-9]* ath* carl9170* htc_* qca wil6210*",
	broadcom = "bnx2* brcm cypress tigon",
	cirrus = "cirrus cs42l43* sdca",
	intel = "e100 hfi1_* i915 intel isci iwlwifi* ixp4xx qat_* xe */ish",
	liquidio = "liquidio",
	marvell = "libertas mwl8k mwlwifi mrvl",
	mediatek = "mediatek mt7* rt[237]*",
	mellanox = "mellanox",
	nfp = "netronome",
	nvidia = "nvidia",
	qcom = "qcom a300_*",
	qlogic = "qlogic qed ql2???_* cbfw-* ctfw-* ct2fw-*",
	radeon = "radeon",
	realtek = "realtek rtlwifi rtw8* rtl_*",
	ti = "ti_* ti ti-connectivity tas* INT8* TAS2* TI* TX* ????-*-0x?.*",
}

function build()
	-- build() runs for every sub-package in the same build directory:
	-- install and split the firmware only once.
	if UTILS.FS.exists(BUILD_DIR .. "/split/.zoi-split") then
		return
	end
	local picks = {}
	for sub, patterns in pairs(split) do
		-- Quoted, so the patterns are expanded inside pick(), in the
		-- firmware directory.
		local quoted = {}
		for pattern in patterns:gmatch("%S+") do
			table.insert(quoted, "'" .. pattern .. "'")
		end
		table.insert(picks, "pick " .. sub .. " " .. table.concat(quoted, " "))
	end
	table.sort(picks)
	cmd(
		[[
		# AMD CPU microcode as an early-load image for the initramfs.
		mkdir -p kernel/x86/microcode
		cat "linux-firmware-$VER"/amd-ucode/microcode_amd*.bin \
			> kernel/x86/microcode/AuthenticAMD.bin
		if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
			touch -d "@$SOURCE_DATE_EPOCH" kernel/x86/microcode/AuthenticAMD.bin
		fi
		echo kernel/x86/microcode/AuthenticAMD.bin |
			bsdtar --uid 0 --gid 0 -cnf - -T - |
			bsdtar --null -cf - --format=newc @- > amd-ucode.img

		rm -rf split
		FW="$PWD/split/other/usr/lib/firmware"
		ZSTD_CLEVEL=19 make -C "linux-firmware-$VER" FIRMWAREDIR="$FW" install-zst
		# dracut copies microcode into the early initramfs byte for byte and
		# cannot read compressed files, so AMD's microcode stays
		# uncompressed (the kernel loads either kind).
		for f in "$FW"/amd-ucode/*.zst; do
			[ -e "$f" ] && zstd -dq --rm "$f"
		done

		# pick SUB PATTERN...: move matching firmware from `other` to SUB.
		pick() {
			sub="$1"
			shift
			cd "$FW"
			for pattern in "$@"; do
				for f in $pattern; do
					[ -e "$f" ] || [ -L "$f" ] || continue
					mkdir -p "$(dirname "../../../../$sub/usr/lib/firmware/$f")"
					mv "$f" "../../../../$sub/usr/lib/firmware/$f"
				done
			done
			cd - >/dev/null
		}
		]] .. table.concat(picks, "\n\t\t") .. [[


		# Symlink identical files within each sub-package.
		for dir in split/*/usr/lib/firmware; do
			make -C "linux-firmware-$VER" FIRMWAREDIR="$PWD/$dir" dedup
		done
		install -Dm644 amd-ucode.img split/amd_ucode/boot/amd-ucode.img
		touch split/.zoi-split
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local src = "linux-firmware-" .. version

	if UTILS.FS.exists(BUILD_DIR .. "/split/" .. sub) then
		cmd([[cp -a "split/$SUB"/. "$ROOT/"]], { check = true, env = { SUB = sub } })
	end

	if sub == "amd_ucode" then
		zlicense(src .. "/LICENSES/LICENSE.amd-ucode")
	else
		-- WHENCE names each file's license; the texts ship with `whence`,
		-- which every firmware sub-package depends on.
		zlicense(src .. "/WHENCE")
		if sub == "whence" then
			zlicense(src .. "/LICENSES")
		end
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Each sub-package's staged files: main and whence ship no firmware;
	-- every vendor sub-package does, compressed with zstd (AMD's CPU
	-- microcode excepted: dracut copies it into the early initramfs as is;
	-- and the files WHENCE lists as RawFile, which upstream never compresses),
	-- and the links `make dedup` made resolve inside the sub-package (qcom's
	-- also in atheros, which it depends on).
	sh.run(
		[[
		F="$ROOT/usr/lib/firmware"
		case "$SUB" in
		main|"")
			test ! -e "$F"
			exit 0
			;;
		whence)
			test ! -e "$F"
			test -n "$(find "$ROOT" -name WHENCE | head -1)"
			exit 0
			;;
		esac
		test -n "$(find "$F" -type f | head -1)"
		if [ "$SUB" = amd_ucode ]; then
			ls "$F"/amd-ucode/microcode_amd*.bin >/dev/null
			if ls "$F"/amd-ucode/*.zst >/dev/null 2>&1; then exit 1; fi
			test -s "$ROOT/boot/amd-ucode.img"
			bsdtar -tf "$ROOT/boot/amd-ucode.img" | grep -qx 'kernel/x86/microcode/AuthenticAMD.bin'
		else
			sed -n 's/^RawFile: *//p' "linux-firmware-$VER/WHENCE" | tr -d '"' > raw-files
			bad="$(find "$F" -type f ! -name '*.zst' -printf '%P\n' | grep -vxFf raw-files | head -5)" || true
			if [ -n "$bad" ]; then
				echo "uncompressed firmware in $SUB: $bad" >&2
				exit 1
			fi
			zstd -tq $(find "$F" -type f -name '*.zst' | head -20)
		fi
		broken="$(find -L "$F" -type l | while read -r l; do
			if [ "$SUB" = qcom ]; then
				t="$(realpath -m --relative-to="$F" "$l")"
				if [ -e "split/atheros/usr/lib/firmware/$t" ]; then continue; fi
			fi
			echo "$l"
		done | head -5)"
		if [ -n "$broken" ]; then
			echo "dangling links in $SUB: $broken" >&2
			exit 1
		fi
	]],
		{ SUB = sub, VER = version }
	)
	return true
end
