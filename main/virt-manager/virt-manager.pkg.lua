local version = ZOI.VERSION or "5.1.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512). It is not signed.
local sha512 =
	"6306500ae442a6ccb36d5f19bc26b0e32984ca145ee8d41a475e175ee4db6c0d253f0cf9d908c30e3269cf7aabdad4bbd30e84f3cd0477f233da1e43e0235e3c"

-- Virtual machines on the desktop, through libvirt, with Arch Linux's
-- patches (patches/): the empty meta-data file cloud-init needs (upstream's,
-- which Fedora has too), and SPICE displays at the right size on HiDPI
-- screens. patches/virtiofs-shared-memory.patch is ours: a shared folder
-- (Add Hardware > Filesystem) turns on the shared memory it needs, which one
-- otherwise has to do by hand before the machine starts.
-- Split as Arch Linux's packages:
--   main:    virt-manager, the window with the machines and their screens
--   install: virt-install, virt-clone and virt-xml for the command line, and
--            the code they share with virt-manager
-- For machines on this computer, @main/libvirt is needed as well (and its
-- services, see there); without it, virt-manager manages those of others.

metadata({
	name = "virt-manager",
	repo = "main",
	version = version,
	revision = "1",
	description = "Desktop tool for managing virtual machines",
	website = "https://virt-manager.org/",
	git = "https://github.com/virt-manager/virt-manager",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Cole Robinson, Daniel P. Berrangé, Pavel Hrdina and the virt-manager contributors",
		website = "https://virt-manager.org/",
	},
	sub_packages = { "main", "install" },
	main_subs = { "main" },
	sub_bins = {
		main = { "virt-manager" },
		install = { "virt-clone", "virt-install", "virt-xml" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
			commands = { "virt-manager" },
			hints = { dnf = "virt-manager", pacman = "virt-manager", apt = "virt-manager" },
		},
		install = {
			commands = { "virt-install" },
			hints = { dnf = "virt-install", pacman = "virt-install", apt = "virtinst" },
		},
	},
	tags = { "python", "gtk", "gui", "virtualization", "kvm" },
	sources = {
		{
			url = "https://github.com/virt-manager/virt-manager/releases/download/v"
				.. version
				.. "/virt-manager-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gettext",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/python",
					-- rst2man
					"zoi:@core/python/docutils",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/python",
					-- where its settings are kept, as Fedora
					"zoi:@main/dconf",
					"zoi:@main/gnome/gtk-vnc",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/gtksourceview4",
					"zoi:@main/gnome/vte:gtk3",
					"zoi:@main/libvirt/glib",
					"zoi:@main/python/pycairo",
					"zoi:@main/python/pygobject",
					"zoi:@main/spice/gtk",
					"zoi:@main/virt-manager:install",
				},
				optional = {
					"zoi:@core/openssh:for connections to other computers",
					"zoi:@main/libayatana-appindicator:for the tray icon",
					"zoi:@main/libvirt:for machines on this computer",
					"zoi:@main/xorg/x11-ssh-askpass:to ask for SSH passwords",
				},
			},
			install = {
				required = {
					"zoi:@core/cpio",
					"zoi:@core/gzip",
					"zoi:@core/libxml2:python",
					"zoi:@core/python",
					"zoi:@core/python/requests",
					-- xorriso, for files from installation media
					"zoi:@extra/libisoburn",
					"zoi:@main/libosinfo",
					"zoi:@main/python/python-libvirt",
					"zoi:@main/python/pygobject",
				},
				optional = {
					"zoi:@core/bash-completion:for the bash completion",
					"zoi:@main/libvirt:for machines on this computer",
					"zoi:@main/libvirt:client:for virt-install's text console",
					"zoi:@main/python/argcomplete:for the bash completion",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/libxml2:python",
			"zoi:@core/python/requests",
			"zoi:@main/gnome/gtk-vnc",
			"zoi:@main/gnome/gtksourceview4",
			"zoi:@main/gnome/vte:gtk3",
			"zoi:@main/libosinfo",
			"zoi:@main/libvirt/glib",
			"zoi:@main/python/python-libvirt",
			"zoi:@main/python/pygobject",
			"zoi:@main/spice/gtk",
		},
	},
})

local src = "virt-manager-" .. version
local main_files = {
	"usr/bin/virt-manager",
	"usr/share/applications",
	"usr/share/glib-2.0",
	"usr/share/icons",
	"usr/share/man/man1/virt-manager.1*",
	"usr/share/metainfo",
	"usr/share/virt-manager/icons",
	"usr/share/virt-manager/ui",
	"usr/share/virt-manager/virtManager",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in 0001-virtinst-cloudinit-include-empty-meta-data-file \
				virt-manager-fix-hidpi-scale virtiofs-shared-memory; do
				patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p.patch"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddefault-hvs=qemu,xen,lxc",
			"-Dcompile-schemas=false",
			"-Dupdate-icon-cache=false",
			"-Dtests=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	sh.run([[
		python -m compileall -q -s "$ROOT" "$ROOT/usr/share/virt-manager"
		python -O -m compileall -q -s "$ROOT" "$ROOT/usr/share/virt-manager"
	]])
	if sub == "main" then
		files.keep(main_files)
	elseif sub == "install" then
		files.remove(main_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The libraries the window loads are there, and its code parses.
		main = [[
			test -s "$ROOT/usr/share/virt-manager/ui/manager.ui"
			test -s "$ROOT/usr/share/applications/virt-manager.desktop"
			test ! -e "$ROOT/usr/share/virt-manager/virtinst"
			python3 - <<'PY'
import gi
for name, wanted in (("GtkVnc", "2.0"), ("GtkSource", "4"), ("LibvirtGLib", "1.0"),
                     ("SpiceClientGtk", "3.0"), ("Vte", "2.91")):
    gi.require_version(name, wanted)
PY
		]],
		-- The definition of a machine, made with libvirt's virtual driver.
		install = [[
			sed "s|/usr/share/virt-manager|$ROOT/usr/share/virt-manager|" "$ROOT/usr/bin/virt-install" > virt-install-test
			export HOME="$PWD"
			test "$(python3 virt-install-test --version)" = "$VER"
			python3 virt-install-test --connect test:///default --name zoi --memory 64 \
				--osinfo generic --disk none --import --print-xml > machine.xml
			grep -q '<name>zoi</name>' machine.xml
			python3 virt-install-test --connect test:///default --name zoi --memory 64 \
				--osinfo generic --disk none --import --print-xml \
				--filesystem /tmp,shared,driver.type=virtiofs > machine.xml
			grep -q '<source type="memfd"/>' machine.xml
			grep -q '<access mode="shared"/>' machine.xml
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
