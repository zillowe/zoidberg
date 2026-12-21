local version = ZOI.VERSION or "1.2.15"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums for the same tarball.
local sha512 =
	"b2354fcaccfa316df7847438ad6b4ca3702be4ca88c46878c198a52ca6c659263b61759d4898e7a73acf64dd0e3004c103fa67a1cbdb2e53212f13368173be23"
-- ALSA Release Team (Package Signing Key v1), listed by Arch Linux.
local signing_key = "F04DF50737AC1A884C4B3D718380596DA6E59C91"

-- The command-line tools of alsa-tools, as Arch Linux builds them, and the
-- firmware loaders as Rocky Linux's alsa-tools-firmware (with its udev rules
-- for Tascam US-122, US-224 and US-428, files/), split as Rocky does:
--   main:     as10k1 and ld10k1 (the EMU10K1 DSP assembler and loader, with
--             liblo10k1 and its effects), hda-verb and hdajacksensetest,
--             cspctl (Sound Blaster 16 CSP), sbiload (OPL2/3 instruments),
--             sscape_ctl and us428control
--   firmware: hdsploader, mixartloader, pcxhrloader, vxloader and
--             usx2yloader, which upload @core/alsa/firmware to the cards,
--             and the Tascam udev rules (through fxload)
--   dev:      liblo10k1's headers, .so link and m4 macro
-- The graphical tools (envy24control, echomixer, hdajackretask, hdspconf,
-- hdspmixer, hwmixvolume, rmedigicontrol, qlo10k1) come with the desktop
-- stack.

metadata({
	name = "tools",
	repo = "core/alsa",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools and firmware loaders for particular sound cards (EMU10K1, HDA, RME, Digigram, Tascam)",
	website = "https://www.alsa-project.org/",
	git = "https://github.com/alsa-project/alsa-tools",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jaroslav Kysela, Takashi Iwai and the ALSA project",
		website = "https://www.alsa-project.org/",
	},
	sub_packages = { "main", "firmware", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"as10k1",
			"cspctl",
			"dl10k1",
			"hda-verb",
			"hdajacksensetest",
			"init_audigy",
			"init_audigy_eq10",
			"init_live",
			"ld10k1",
			"ld10k1d",
			"lo10k1",
			"sbiload",
			"sscape_ctl",
			"us428control",
		},
		firmware = { "hdsploader", "mixartloader", "pcxhrloader", "usx2yloader", "vxloader" },
		dev = {},
	},
	sub_provides = {
		main = { "liblo10k1.so" },
		firmware = {},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "hda-verb" },
			hints = { dnf = "alsa-tools", pacman = "alsa-tools", apt = "alsa-tools" },
		},
		firmware = {
			commands = { "hdsploader" },
			hints = { dnf = "alsa-tools-firmware", pacman = "alsa-tools", apt = "alsa-firmware-loaders" },
		},
	},
	tags = { "c", "cli", "audio", "alsa", "sound", "firmware" },
	sources = {
		{
			url = "https://www.alsa-project.org/files/pub/tools/alsa-tools-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/gcc",
					-- hdajacksensetest
					"zoi:@core/glib2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/bash",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			firmware = {
				required = {
					"zoi:@core/alsa/firmware",
					"zoi:@core/alsa/lib",
					"zoi:@core/fxload",
					"zoi:@core/glibc",
					"zoi:@core/systemd",
				},
				optional = {
					"zoi:@core/alsa/tools: us428control, which the Tascam rules start",
				},
			},
			dev = {
				required = {
					"zoi:@core/alsa/tools",
				},
			},
		},
	},
})

local src = "alsa-tools-" .. version
-- The tools built, each its own autotools project; as10k1 comes before
-- ld10k1, whose effects it assembles.
local tools = {
	"as10k1",
	"ld10k1",
	"hda-verb",
	"hdajacksensetest",
	"sb16_csp",
	"seq/sbiload",
	"sscape_ctl",
	"us428control",
	"hdsploader",
	"mixartloader",
	"pcxhrloader",
	"vxloader",
	"usx2yloader",
}

function prepare()
	once.run("prepared", function()
		-- fxload is in /usr/bin.
		sh.run([[sed -i 's|^LOADER=/sbin/fxload|LOADER=/usr/bin/fxload|' "$SRC/usx2yloader/tascam_fw.in"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		for _, tool in ipairs(tools) do
			-- As Arch Linux: ld10k1's daemon in /usr/bin too.
			autotools.configure(src .. "/" .. tool, { "--sbindir=/usr/bin" })
			autotools.make(src .. "/" .. tool)
		end
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them). The Tascam scripts go where udev runs
	-- them (as Rocky Linux), with Rocky's rules instead of the hotplug map.
	for _, tool in ipairs(tools) do
		sh.run([[make -C "$SRC/$TOOL" DESTDIR="$ROOT" hotplugdir=/usr/lib/udev install]], { SRC = src, TOOL = tool })
	end
	files.remove({ "usr/lib/*.la", "usr/lib/udev/tascam_fw.usermap" })
	sh.run([[install -Dm644 "$PKGLUADIR/files/90-alsa-tools-firmware.rules" -t "$ROOT/usr/lib/udev/rules.d"]])

	local firmware = {
		"usr/bin/hdsploader",
		"usr/bin/mixartloader",
		"usr/bin/pcxhrloader",
		"usr/bin/usx2yloader",
		"usr/bin/vxloader",
		"usr/lib/udev",
	}
	local dev = { "usr/include", "usr/lib/liblo10k1.so", "usr/share/aclocal" }
	if sub == "firmware" then
		files.keep(firmware)
	elseif sub == "dev" then
		files.keep(dev)
	else
		files.remove(firmware)
		files.remove(dev)
	end

	-- The tools' READMEs.
	if sub ~= "dev" then
		sh.run(
			[[
			for t in $TOOLS; do
				# The loaders' in firmware, the others' in main.
				case "$t" in
				*loader) [ "$SUB" = firmware ] || continue ;;
				*) [ "$SUB" = main ] || continue ;;
				esac
				[ -s "$SRC/$t/README" ] || continue
				install -Dm644 "$SRC/$t/README" "$ROOT/usr/share/doc/alsa-tools/$(basename "$t")/README"
			done
		]],
			{ SRC = src, SUB = sub, TOOLS = table.concat(tools, " ") }
		)
	end

	zlicense(src .. "/as10k1/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# The assembler assembles one of its examples.
			out="$(mktemp -d)"
			"$ROOT/usr/bin/as10k1" -o "$out/blank.emu10k1" "$SRC/as10k1/examples/blank.asm"
			test -s "$out/blank.emu10k1"
			test -f "$ROOT/usr/share/ld10k1/effects/simple.emu10k1"
			test -e "$ROOT/usr/lib/liblo10k1.so.0"
			test -x "$ROOT/usr/bin/ld10k1d" && test ! -e "$ROOT/usr/sbin"
			ls "$ROOT"/usr/share/sounds/opl3/std.sb >/dev/null
		]],
		firmware = [[
			grep -qx 'LOADER=/usr/bin/fxload' "$ROOT/usr/lib/udev/tascam_fw"
			test -x "$ROOT/usr/lib/udev/tascam_fpga"
			test -f "$ROOT/usr/lib/udev/rules.d/90-alsa-tools-firmware.rules"
		]],
		dev = [[
			test -f "$ROOT/usr/include/lo10k1/lo10k1.h"
			test -f "$ROOT/usr/share/aclocal/ld10k1.m4"
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
