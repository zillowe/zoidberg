local version = ZOI.VERSION or "26.134.222"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (freedesktop.org); the hash matches Alpine
-- Linux's APKBUILD (sha512). Upstream signs nothing (Arch Linux builds the
-- git tag). patches/0001 is the upstream commit Arch Linux cherry-picks
-- (merge request 388), as Alpine Linux carries it; its sha512 matches the
-- APKBUILD.
local sha512 =
	"73328b70abaa8b9e4449f9c460e1654ee8b2a8d2b517c72004479abe6e0c99e26e8916c70b68dd5a78defd396aadad04695ee19d5c444ae62bef23488807ed7b"

-- The graphical boot splash, as Arch Linux builds it: the DRM and frame
-- buffer renderers, Pango and FreeType labels, udev, systemd integration,
-- the two-step (spinner, bgrt), script, fade-throbber, space-flares,
-- tribar, text and details themes, the manual pages, Adwaita Sans in place
-- of Cantarell in the themes and keymap rendering (Adwaita Mono for
-- monospace text, @main/fonts/adwaita-fonts), and the bgrt theme (the
-- firmware's logo) as the built-in default, with the XKB keymap fix Arch Linux
-- applies (patches/0001). Differences from Arch Linux:
-- - Zoidberg's initramfs is dracut's (@core/dracut ships the plymouth
--   module, which runs this package's plymouth-populate-initrd), so
--   upstream's plymouth-update-initrd keeps calling dracut -f, and
--   Arch Linux's mkinitcpio hooks, shutdown drop-in and font helper
--   are left out.
-- - The Parlex logo (/usr/share/pixmaps/parlex-logo.png and the dark
--   wordmark as the spinner's watermark, from @core/filesystem) in place
--   of Arch Linux's. bgrt stays the built-in default, as in Arch Linux;
--   @main/parlex/plymouth-theme (on the desktops) makes its parlex theme
--   the default.
-- - Its units only start with `splash` (or Fedora's `rhgb`) on the kernel
--   command line. Upstream starts it at every boot, and draws the boot's
--   messages itself without them: whoever chose the boot's text gets the
--   console's, also for the disk's password.
-- - /etc/os-release as the release file (Zoidberg has no
--   /etc/system-release).
-- Split: main, dev (headers, .so links and pkg-config files) and x11 (the
-- X11 renderer for testing themes in a window; GTK 3, optional in Arch
-- Linux too). Upstream has no tests; test() checks the staged files.

metadata({
	name = "plymouth",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Graphical boot splash screen",
	website = "https://www.freedesktop.org/wiki/Software/Plymouth/",
	git = "https://gitlab.freedesktop.org/plymouth/plymouth",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ray Strode and the Plymouth contributors",
		website = "https://gitlab.freedesktop.org/plymouth/plymouth",
	},
	sub_packages = { "main", "dev", "x11" },
	main_subs = { "main" },
	sub_bins = {
		main = { "plymouth", "plymouthd", "plymouth-set-default-theme" },
		dev = {},
		x11 = {},
	},
	sub_provides = {
		main = { "libply.so", "libply-boot-client.so", "libply-splash-core.so", "libply-splash-graphics.so" },
		dev = {},
		x11 = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/logrotate.d/bootlog",
			"${usrroot}/etc/plymouth/plymouthd.conf",
		},
		dev = {},
		x11 = {},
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
			libs = { "libply.so.5" },
			commands = { "plymouth" },
			hints = { dnf = "plymouth", pacman = "plymouth", apt = "plymouth" },
		},
	},
	tags = { "c", "boot", "splash", "graphics" },
	sources = {
		{
			url = "https://www.freedesktop.org/software/plymouth/releases/plymouth-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
		{ path = "patches/0001-ply-device-manager-fix-default-XKB-keymap-fallback-o.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The manual pages (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook/xml",
					"zoi:@core/docbook/xsl",
					-- The Parlex logos.
					"zoi:@core/filesystem",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libdrm",
					"zoi:@core/libpng",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/sed",
					"zoi:@core/systemd",
					"zoi:@core/xkeyboard-config",
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/libevdev",
					-- rsvg-convert, for the spinner's watermark.
					"zoi:@main/librsvg",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					-- With grep and sed: plymouth-set-default-theme, which
					-- @main/parlex/plymouth-theme runs right after this is
					-- installed. It fails without them.
					"zoi:@core/coreutils",
					"zoi:@core/filesystem",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/grep",
					"zoi:@core/libdrm",
					"zoi:@core/libpng",
					"zoi:@core/libxkbcommon",
					"zoi:@core/sed",
					"zoi:@core/systemd:libs",
					"zoi:@core/xkeyboard-config",
					"zoi:@main/cairo",
					"zoi:@main/fonts/adwaita-fonts",
					"zoi:@main/libevdev",
					"zoi:@main/pango",
				},
				optional = {
					"zoi:@main/plymouth:x11:the X11 renderer",
				},
			},
			dev = {
				required = {
					"zoi:@main/plymouth",
				},
			},
			x11 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/cairo",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/plymouth",
				},
			},
		},
	},
})

local src = "plymouth-" .. version
local x11_files = { "usr/lib/plymouth/renderers/x11.so" }
local dev_files = {
	"usr/include",
	"usr/lib/libply*.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i ../0001-ply-device-manager-fix-default-XKB-keymap-fallback-o.patch
			# As Arch Linux: bgrt as the default theme, and Adwaita Sans and
			# Adwaita Mono instead of Cantarell.
			sed -i 's/^Theme=spinner$/Theme=bgrt/' src/plymouthd.defaults
			grep -q '^Theme=bgrt$' src/plymouthd.defaults
			sed -i 's/Cantarell/Adwaita Sans/
				/TitleFont=Adwaita/a MonospaceFont=Adwaita Mono 12' scripts/keymap-render.py themes/*/*.plymouth.desktop
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dlogo=/usr/share/pixmaps/parlex-logo.png",
			"-Drelease-file=/etc/os-release",
			"-Dudev=enabled",
			"-Dpango=enabled",
			"-Dfreetype=enabled",
			"-Dgtk=enabled",
			"-Ddrm=true",
			"-Ddocs=true",
			"-Dsystemd-integration=true",
		})
		meson.compile("build")
		-- The spinner's watermark, as Arch Linux makes it from its logo.
		sh.run([[rsvg-convert /usr/share/pixmaps/parlex-logo-text-dark.svg -o parlex-logo-text-dark.png]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	sh.run([[
		rm -rf "$ROOT/run"
		install -Dm644 parlex-logo-text-dark.png "$ROOT/usr/share/plymouth/themes/spinner/watermark.png"
		# Each is there once: one of the two is enough.
		for unit in start poweroff reboot halt kexec; do
			f="$ROOT/usr/lib/systemd/system/plymouth-$unit.service"
			grep -qx 'ConditionKernelCommandLine=!plymouth.enable=0' "$f"
			sed -i '/^ConditionKernelCommandLine=!plymouth.enable=0$/a ConditionKernelCommandLine=|splash\nConditionKernelCommandLine=|rhgb' "$f"
		done
	]])
	if sub == "main" then
		files.remove(x11_files)
		files.remove(dev_files)
	elseif sub == "x11" then
		files.keep(x11_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/plymouth" --help | grep "display-message"
			grep -q '^Theme=bgrt$' "$ROOT/usr/share/plymouth/plymouthd.defaults"
			for p in two-step label-pango label-freetype script details text renderers/drm renderers/frame-buffer; do
				test -e "$ROOT/usr/lib/plymouth/$p.so"
			done
			test -x "$ROOT/usr/lib/plymouth/plymouth-populate-initrd"
			grep -q 'dracut' "$ROOT/usr/lib/plymouth/plymouth-update-initrd"
			grep -q 'Adwaita Sans' "$ROOT/usr/share/plymouth/themes/spinner/spinner.plymouth"
			test -s "$ROOT/usr/share/plymouth/themes/spinner/watermark.png"
			# What choosing a theme runs, with the tools named above.
			d="$(mktemp -d)"
			export PLYMOUTH_CONFDIR="$d" PLYMOUTH_DATADIR="$ROOT/usr/share" PLYMOUTH_POLICYDIR="$ROOT/usr/share/plymouth" \
				PLYMOUTH_PLUGIN_PATH="$ROOT/usr/lib/plymouth/"
			"$ROOT/usr/bin/plymouth-set-default-theme" spinner
			grep -x 'Theme=spinner' "$d/plymouthd.conf"
			rm -r "$d"
			for unit in start poweroff reboot halt kexec; do
				test "$(grep -cEx 'ConditionKernelCommandLine=[|](splash|rhgb)' "$ROOT/usr/lib/systemd/system/plymouth-$unit.service")" = 2
			done
			ls "$ROOT"/usr/share/man/man8/plymouthd.8* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/plymouth-1/ply/ply-utils.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" ply-splash-core
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion ply-splash-core)" = "$VER"
		]],
		x11 = [[readelf -d "$ROOT/usr/lib/plymouth/renderers/x11.so" | grep -q 'libgtk-3']],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
