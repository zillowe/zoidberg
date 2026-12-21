local version = ZOI.VERSION or "2026.09.2"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest (which saves the same tarball as
-- sof-firmware-<version>.tar.gz). Upstream publishes no signature.
local sha512 =
	"016c3ba08fb73553fa581e8ce7b9c19ceb5b0575d79d50da46b158a4a3e71ac4a30eba6914fe45f9264f56bd9541453e319dbfe01a5fc57f3e7650f624be8f9f"

-- Sound Open Firmware for Intel audio DSPs (and topologies), as Rocky Linux's
-- alsa-sof-firmware: the release's firmware, libraries and topologies under
-- /usr/lib/firmware/intel, with sof-ace-tplg linking to sof-ipc4-tplg,
-- without the NXP and MediaTek topologies (Arm boards), and with the SST
-- topology for Skylake HDA DSPs built by alsatplg. Compressed with zstd (as
-- linux-firmware here; the kernel reads either); not stripped (it runs on
-- the DSP). Without the release's prebuilt sof-logger tools (as Rocky).
--   main: the firmware and topologies
--   ldc:  the log dictionaries (.ldc) sof-logger decodes firmware traces
--         with (Rocky Linux's alsa-sof-firmware-debug)

metadata({
	name = "sof-firmware",
	repo = "core/alsa",
	version = version,
	revision = "1",
	debug = { strip = "none" },
	description = "Sound Open Firmware (SOF) for Intel audio DSPs, with topologies",
	website = "https://www.sofproject.org/",
	git = "https://github.com/thesofproject/sof-bin",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Sound Open Firmware project (Intel)",
		website = "https://www.sofproject.org/",
	},
	sub_packages = { "main", "ldc" },
	main_subs = { "main" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "firmware", "audio", "alsa", "sound", "intel" },
	sources = {
		{
			url = "https://github.com/thesofproject/sof-bin/releases/download/v"
				.. version
				.. "/sof-bin-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- alsatplg, and the SST topology's source
					"zoi:@core/alsa/topology-conf",
					"zoi:@core/alsa/utils:topology",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {},
			ldc = {
				required = {
					"zoi:@core/alsa/sof-firmware",
				},
			},
		},
	},
})

local src = "sof-bin-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			# As Rocky Linux: the firmware tree, the IPC4 topology link, no
			# Arm boards' topologies, and the Skylake SST topology.
			mkdir -p firmware/intel
			for d in sof sof-ipc4 sof-ipc4-lib sof-ipc4-tplg sof-tplg; do
				mv "$d" firmware/intel/
			done
			ln -s sof-ipc4-tplg firmware/intel/sof-ace-tplg
			rm -f Notice.NXP LICENCE.NXP
			rm -rf firmware/intel/sof-tplg/sof-imx8* firmware/intel/sof-tplg/sof-mt8*
			alsatplg -c /usr/share/alsa/topology/hda-dsp/skl_hda_dsp_generic-tplg.conf \
				-o firmware/skl_hda_dsp_generic-tplg.bin
			# Compressed, the links pointing at the compressed files.
			find -P firmware -type f \( -name '*.ri' -o -name '*.bin' -o -name '*.llext' -o -name '*.tplg' \) \
				-exec zstd -q -19 --rm {} +
			find -P firmware -type l \( -name '*.ri' -o -name '*.bin' -o -name '*.llext' -o -name '*.tplg' \) |
				while read -r link; do
					target="$(readlink "$link")"
					rm "$link"
					ln -s "$target.zst" "$link.zst"
				done
			chmod -R u=rwX,go=rX firmware
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	sh.run(
		[[
		install -d "$ROOT/usr/lib/firmware"
		cp -a "$SRC"/firmware/. "$ROOT/usr/lib/firmware/"
		cd "$ROOT/usr/lib/firmware"
		if [ "$SUB" = ldc ]; then
			find . ! -type d ! -name '*.ldc' -delete
			find . -type d -empty -delete
		else
			find . -name '*.ldc' -delete
			install -Dm644 "$OLDPWD/$SRC"/README* "$OLDPWD/$SRC"/manifest.txt -t "$ROOT/usr/share/doc/sof-firmware"
		fi
	]],
		{ SRC = src, SUB = sub }
	)
	zlicense(src .. "/LICENCE.Intel")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "ldc" then
		sh.run([[find "$ROOT/usr/lib/firmware/intel" -name '*.ldc' | grep -q .]])
		return true
	end
	sh.run([[
		fw="$ROOT/usr/lib/firmware"
		test -L "$fw/intel/sof-ace-tplg"
		test -f "$fw/skl_hda_dsp_generic-tplg.bin.zst"
		find "$fw/intel/sof" "$fw/intel/sof-ipc4" -name '*.ri.zst' | grep -q .
		find "$fw/intel/sof-tplg" -name '*.tplg.zst' | grep -q .
		# Nothing left uncompressed, and no link dangles.
		test -z "$(find "$fw" -type f \( -name '*.ri' -o -name '*.tplg' -o -name '*.llext' \))"
		test -z "$(find "$fw" -xtype l)"
		# zstd reads every file back.
		find "$fw" -type f -name '*.zst' -exec zstd -q -t {} +
	]])
	return true
end
