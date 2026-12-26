local version = ZOI.VERSION or "3.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the 3.0 tag; the hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds the git tag signed by Jonas Ådahl
-- (8307C0A224BABDA1BABD0EB9A6EEEC9E0136164A), which needs a checkout.
local sha512 =
	"24bc06d7efcd666f1f75ba605253d8ce3e65bf0d77abdb16f8866e1ceb74b4b34e1d8858009aca2aee8ac66a70388b61cf836524c8abd363fe5ec0f2141966e6"

-- The D-Bus service that tells desktops (GNOME Shell, KDE Plasma) about
-- dual-GPU systems, so applications can be launched on the discrete GPU.
-- As Arch Linux builds it (with the gtk-doc reference), split as Arch:
--   main: switcheroo-control, switcherooctl, the unit, udev hwdb and D-Bus
--         files
--   docs: the API reference (Arch's switcheroo-control-docs)
-- switcherooctl is Python and needs PyGObject. Upstream's tests run as in
-- Arch Linux (dbus-python, python-dbusmock, PyGObject and umockdev).

metadata({
	name = "switcheroo-control",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "D-Bus service to check the availability of dual-GPU",
	website = "https://gitlab.freedesktop.org/hadess/switcheroo-control",
	git = "https://gitlab.freedesktop.org/hadess/switcheroo-control",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bastien Nocera and the switcheroo-control contributors",
		website = "https://gitlab.freedesktop.org/hadess/switcheroo-control",
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "switcherooctl" },
		docs = {},
	},
	sub_provides = {
		main = {},
		docs = {},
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
			commands = { "switcherooctl" },
			hints = { dnf = "switcheroo-control", pacman = "switcheroo-control", apt = "switcheroo-control" },
		},
	},
	tags = { "c", "daemon", "dbus", "gpu", "hardware" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/hadess/switcheroo-control/-/archive/"
				.. version
				.. "/switcheroo-control-"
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
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gtk-doc",
					"zoi:@core/libdrm",
					"zoi:@core/libgudev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					-- upstream's tests
					"zoi:@core/umockdev",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
					"zoi:@main/python/python-dbusmock",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libdrm",
					"zoi:@core/libgudev",
					"zoi:@core/python",
					"zoi:@core/systemd",
					-- switcherooctl
					"zoi:@main/python/pygobject",
				},
			},
			docs = {},
		},
	},
})

local src = "switcheroo-control-" .. version
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dgtk_doc=true", "-Dtests=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(docs_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the staged files.
		main = [[
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/lib/switcheroo-control"
			test -x "$ROOT/usr/bin/switcherooctl"
			test -f "$ROOT/usr/lib/systemd/system/switcheroo-control.service"
			test -f "$ROOT/usr/share/dbus-1/system.d/net.hadess.SwitcherooControl.conf"
			test -f "$ROOT/usr/lib/udev/hwdb.d/30-pci-intel-gpu.hwdb"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/switcheroo-control"]],
	}
	sh.run(checks[sub])
	return true
end
