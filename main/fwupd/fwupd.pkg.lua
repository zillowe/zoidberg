local version = ZOI.VERSION or "2.1.10"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Alpine
-- Linux's APKBUILD and Fedora's sources file (sha512). Arch Linux builds the
-- git tag signed by Richard Hughes (163EB50119225DB3DF8F49EA17ACBA8DFA970E17),
-- which needs a checkout.
local sha512 =
	"88a787fdc17dc54f8b557f0540f86ce643351b16308102fea056afb2c0e4a5320ed9f2382c78a30210a47f061e650f25dc22c4927a55ce31209506f7726faef4"

-- The firmware update daemon (LVFS) GNOME Software, KDE Discover and
-- fwupdmgr use, built and split as Arch Linux's fwupd packages: GnuTLS and
-- libcrypto, libcurl downloads, Passim sharing (p2p_policy none, as Arch),
-- polkit, systemd and logind, libdrm, libmnl, BlueZ, TPM 2.0 (tpm2-tss),
-- valgrind annotations, GObject introspection data, the gi-docgen reference,
-- the manual pages, the ModemManager plugin, a distribution-supported build,
-- the refresh timer running as the fwupd user (Arch's sysusers file and
-- polkit rule, files/), the UEFI capsule plugin using fwupd-efi's
-- application with its pre-rendered splash images (rendered at build time
-- with PyCairo, PyGObject's Pango and the Noto fonts), and the umockdev
-- tests (python-dbusmock):
--   main:         fwupd, fwupdmgr, fwupdtool, libfwupd.so.3 with its
--                 typelib, the plugins, units, D-Bus and polkit files
--   dev:          libfwupd's headers, .so link, pkg-config file, GIR and
--                 Vala API
--   docs:         the API references (Arch's fwupd-docs)
--   modemmanager: the ModemManager plugin (Arch's fwupd-modemmanager)
-- Differences from Arch Linux:
-- - Host Security ID support only on x86 (Arch builds x86_64 only).
-- - Under Secure Boot its EFI application is started directly, not through
--   shim, which ZoiOS does not install: Zoi signs the application with the
--   owner's key. fwupd refuses UEFI updates there otherwise.
-- As Arch Linux: dbxtool is renamed fwupd-dbxtool (efivar's package has a
-- dbxtool of its own), and the MSR module is not loaded at boot.

metadata({
	name = "fwupd",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Daemon to allow session software to update device firmware",
	website = "https://fwupd.org/",
	git = "https://github.com/fwupd/fwupd",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes, Mario Limonciello and the fwupd contributors",
		website = "https://fwupd.org/",
	},
	sub_packages = { "main", "dev", "docs", "modemmanager" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fwupdmgr", "fwupdtool", "fwupd-dbxtool" },
		dev = {},
		docs = {},
		modemmanager = {},
	},
	sub_provides = {
		main = { "libfwupd.so" },
		dev = {},
		docs = {},
		modemmanager = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/fwupd/fwupd.conf",
			"${usrroot}/etc/fwupd/remotes.d/lvfs-testing.conf",
			"${usrroot}/etc/fwupd/remotes.d/lvfs.conf",
			"${usrroot}/etc/fwupd/remotes.d/vendor-directory.conf",
		},
		dev = {},
		docs = {},
		modemmanager = {},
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
			libs = { "libfwupd.so.3" },
			commands = { "fwupdmgr" },
			hints = { dnf = "fwupd", pacman = "fwupd", apt = "fwupd" },
		},
	},
	tags = { "c", "daemon", "dbus", "firmware", "uefi", "library" },
	sources = {
		{
			url = "https://github.com/fwupd/fwupd/releases/download/" .. version .. "/fwupd-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnutls",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libdrm",
					"zoi:@core/libmbim",
					"zoi:@core/libmnl",
					"zoi:@core/libqmi",
					"zoi:@core/libusb",
					"zoi:@core/meson",
					"zoi:@core/modemmanager:libs",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/python",
					-- fwupd's code generators and the manual pages.
					"zoi:@core/python/jinja2",
					"zoi:@core/python/markdown",
					"zoi:@core/readline",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/tpm2-tss",
					"zoi:@core/util-linux:libs",
					"zoi:@core/vala",
					"zoi:@core/valgrind:dev",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/libxmlb:dev",
					"zoi:@main/passim:dev",
					-- The UEFI capsule splash images: make-images.py renders
					-- them with PyCairo and Pango (PangoCairo typelibs,
					-- cairo-1.0 from gobject-introspection) in the Noto fonts.
					"zoi:@core/gobject-introspection:runtime",
					"zoi:@main/fonts/noto-fonts",
					"zoi:@main/fonts/noto-fonts-cjk",
					"zoi:@main/pango",
					"zoi:@main/python/pycairo",
					"zoi:@main/python/pygobject",
					-- The umockdev tests (Arch Linux's checkdepends).
					"zoi:@core/umockdev",
					"zoi:@core/umockdev:dev",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/python-dbusmock",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libdrm",
					"zoi:@core/libmnl",
					"zoi:@core/libusb",
					"zoi:@core/openssl",
					"zoi:@core/polkit",
					"zoi:@core/readline",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/tpm2-tss",
					"zoi:@core/util-linux:libs",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/fwupd-efi",
					"zoi:@main/libxmlb",
					"zoi:@main/passim",
					"zoi:@main/shared-mime-info",
					"zoi:@main/udisks2",
				},
				optional = {
					"zoi:@core/bluez:to update Bluetooth devices",
					"zoi:@main/fwupd:modemmanager:to update modem firmware",
					"zoi:@main/python/dbus-python:for the firmware packaging tools",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/fwupd",
				},
			},
			docs = {},
			modemmanager = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libmbim",
					"zoi:@core/libqmi",
					"zoi:@core/modemmanager:libs",
					"zoi:@main/fwupd",
					"zoi:@main/libxmlb",
				},
			},
		},
	},
})

local src = "fwupd-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libfwupd.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/doc" }
local modemmanager_files = { "usr/lib/fwupd-" .. version .. "/libfu_plugin_modem_manager.so" }

function build()
	once.run("built", function()
		local flags = {
			"-Ddocs=enabled",
			"-Dman=true",
			"-Defi_binary=false",
			"-Dsupported_build=enabled",
			"-Dsystemd_unit_user=fwupd",
			"-Dp2p_policy=none",
		}
		-- Host Security ID checks exist for x86 only.
		if SYSTEM.ARCH ~= "amd64" then
			table.insert(flags, "-Dhsi=disabled")
		end
		meson.setup(src, "build", flags)
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	sh.run([[
		# As Arch Linux: the fwupd user for the refresh timer and the polkit
		# rule letting it refresh the remotes.
		install -Dm644 "$PKGLUADIR/files/fwupd.sysusers" "$ROOT/usr/lib/sysusers.d/fwupd.conf"
		install -Dm644 -t "$ROOT/usr/share/polkit-1/rules.d" "$PKGLUADIR/files/fwupd-refresh.rules"
		rm -rf "$ROOT/usr/lib/installed-tests" "$ROOT/usr/share/installed-tests"
		# efivar ships a dbxtool of its own.
		mv "$ROOT/usr/bin/dbxtool" "$ROOT/usr/bin/fwupd-dbxtool"
		mv "$ROOT/usr/share/man/man1/dbxtool.1" "$ROOT/usr/share/man/man1/fwupd-dbxtool.1"
		# As Arch Linux: the msr module is not loaded at boot.
		rm -f "$ROOT/usr/lib/modules-load.d/fwupd-msr.conf"
		cat >>"$ROOT/etc/fwupd/fwupd.conf" <<-'EOF'

		[uefi_capsule]
		# Zoi signs fwupd's EFI application itself; there is no shim to start it.
		DisableShimForSecureBoot=true
		EOF
	]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
		files.remove(modemmanager_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	elseif sub == "modemmanager" then
		files.keep(modemmanager_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then the staged files.
		main = [[
			# GLib looks up the proxy in the settings schemas; an install hook
			# compiles them, which does not run here.
			glib-compile-schemas /usr/share/glib-2.0/schemas
			meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib:$ROOT/usr/lib/fwupd-$VER"
			# Not --version, which asks the daemon.
			"$ROOT/usr/bin/fwupdmgr" --help | grep get-devices
			test -x "$ROOT/usr/lib/fwupd/fwupd"
			test -f "$ROOT/usr/lib/systemd/system/fwupd.service"
			grep -q 'User=fwupd' "$ROOT/usr/lib/systemd/system/fwupd-refresh.service"
			test -f "$ROOT/usr/lib/sysusers.d/fwupd.conf"
			test -f "$ROOT/usr/share/polkit-1/rules.d/fwupd-refresh.rules"
			test -f "$ROOT/etc/fwupd/remotes.d/lvfs.conf"
			sed -n '/^\[uefi_capsule\]$/,$p' "$ROOT/etc/fwupd/fwupd.conf" |
				grep -qx 'DisableShimForSecureBoot=true'
			test ! -e "$ROOT/usr/lib/fwupd-$VER/libfu_plugin_modem_manager.so"
			test -s "$ROOT/usr/lib/girepository-1.0/Fwupd-2.0.typelib"
			python3 -c 'import sys, zipfile; assert any(n.endswith(".bmp") for n in zipfile.ZipFile(sys.argv[1]).namelist())' \
				"$ROOT/usr/share/fwupd/uefi-capsule-ux.zip"
			ls "$ROOT"/usr/share/man/man1/fwupdmgr.1* >/dev/null
		]],
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion fwupd)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Fwupd-2.0.gir"
		]],
		docs = [[ls -d "$ROOT"/usr/share/doc/*/ >/dev/null]],
		modemmanager = [[
			lib="$ROOT/usr/lib/fwupd-$VER/libfu_plugin_modem_manager.so"
			readelf -d "$lib" | grep -q 'libmm-glib'
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
