local version = ZOI.VERSION or "2.12.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (configure already generated). Upstream signs
-- nothing; the hash matches Fedora's sources file (sha512), published for
-- 2.12.0 (Arch Linux builds the 2.12.1 git tag).
local sha512 =
	"b9967fc5acf744599e8255520d21eb601450f0cd79082d2c2019497027915e08e9ed2d6147889cddbe969a944881e67b52d1f0cc9cd89b3c230b9310c463e2cc"

-- The disk management daemon desktops use (GNOME Disks, Nautilus and gvfs,
-- KDE's Solid), built and split as Arch Linux's udisks2 packages (the Btrfs
-- and LVM2 modules, GObject introspection data, the gtk-doc API reference
-- and the D-Bus interface description):
--   main:  udisksd, udisksctl, libudisks2.so.0 with its headers, the units,
--          udev rules, D-Bus and polkit files
--   btrfs: the Btrfs module (Arch's udisks2-btrfs)
--   lvm2:  the LVM2 module (Arch's udisks2-lvm2)
--   docs:  the API reference (Arch's udisks2-docs)
-- libblockdev's plugins are loaded at run time; main needs the ones udisksd
-- uses by default, as Arch Linux lists them.

metadata({
	name = "udisks2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Daemon, tools and libraries to access and manipulate disks and storage devices",
	website = "https://www.freedesktop.org/wiki/Software/udisks/",
	git = "https://github.com/storaged-project/udisks",
	-- The daemon and tools GPL-2.0-or-later, the library LGPL-2.0-or-later.
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Zeuthen and the storaged project",
		website = "https://github.com/storaged-project",
	},
	sub_packages = { "main", "btrfs", "lvm2", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "udisksctl", "umount.udisks2" },
		btrfs = {},
		lvm2 = {},
		docs = {},
	},
	sub_provides = {
		main = { "libudisks2.so" },
		btrfs = {},
		lvm2 = {},
		docs = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/udisks2/udisks2.conf" },
		btrfs = {},
		lvm2 = {},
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
			libs = { "libudisks2.so.0" },
			commands = { "udisksctl" },
			hints = { dnf = "udisks2", pacman = "udisks2", apt = "udisks2" },
		},
	},
	tags = { "c", "daemon", "storage", "dbus", "library" },
	sources = {
		{
			url = "https://github.com/storaged-project/udisks/releases/download/udisks-"
				.. version
				.. "/udisks-"
				.. version
				.. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libgudev",
					-- The manual pages (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook-xsl",
					"zoi:@core/libxslt",
					"zoi:@core/lvm2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@main/libblockdev",
					"zoi:@main/libblockdev:btrfs",
					"zoi:@main/libblockdev:crypto",
					"zoi:@main/libblockdev:fs",
					"zoi:@main/libblockdev:loop",
					"zoi:@main/libblockdev:lvm",
					"zoi:@main/libblockdev:mdraid",
					"zoi:@main/libblockdev:nvme",
					"zoi:@main/libblockdev:part",
					"zoi:@main/libblockdev:smart",
					"zoi:@main/libblockdev:swap",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/acl",
					-- A running D-Bus system bus is needed by default.
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libgudev",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@main/libblockdev",
					-- Loaded by libblockdev at run time; udisksd needs them for
					-- its default operation.
					"zoi:@main/libblockdev:crypto",
					"zoi:@main/libblockdev:fs",
					"zoi:@main/libblockdev:loop",
					"zoi:@main/libblockdev:mdraid",
					"zoi:@main/libblockdev:nvme",
					"zoi:@main/libblockdev:part",
					"zoi:@main/libblockdev:smart",
					"zoi:@main/libblockdev:swap",
				},
				optional = {
					"zoi:@main/udisks2:btrfs:for the Btrfs module",
					"zoi:@main/udisks2:lvm2:for the LVM2 module",
					"zoi:@main/udisks2:docs:for the API reference",
					"zoi:@core/btrfs-progs:for Btrfs file systems",
					"zoi:@core/dosfstools:for FAT file systems",
					"zoi:@core/e2fsprogs:for ext2, ext3 and ext4 file systems",
					"zoi:@core/exfatprogs:for exFAT file systems",
					"zoi:@core/f2fs-tools:for F2FS file systems",
					"zoi:@core/less:the default pager of udisksctl dump",
					"zoi:@core/nilfs-utils:for NILFS file systems",
					"zoi:@core/xfsprogs:for XFS file systems",
				},
			},
			btrfs = {
				required = {
					"zoi:@core/btrfs-progs",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/libblockdev",
					"zoi:@main/libblockdev:btrfs",
					"zoi:@main/udisks2",
				},
			},
			lvm2 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/lvm2",
					"zoi:@main/libblockdev",
					"zoi:@main/libblockdev:lvm",
					"zoi:@main/udisks2",
				},
			},
			docs = {},
		},
	},
})

local src = "udisks-" .. version
local module_files = function(mod)
	return {
		"usr/lib/udisks2/modules/libudisks2_" .. mod .. ".so",
		"usr/lib/pkgconfig/udisks2-" .. mod .. ".pc",
		"usr/share/polkit-1/actions/org.freedesktop.UDisks2." .. mod .. ".policy",
	}
end
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--libexecdir=/usr/lib",
			"--sbindir=/usr/bin",
			"--with-systemdsystemunitdir=/usr/lib/systemd/system",
			"--disable-static",
			"--enable-btrfs",
			"--enable-lvm2",
			"--enable-gtk-doc",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run(
		[[
		find "$ROOT" -name '*.la' -delete
		# As Arch Linux: the D-Bus interface description, for bindings.
		install -Dm644 "$SRC/data/org.freedesktop.UDisks2.xml" -t "$ROOT/usr/share/dbus-1/interfaces/"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(module_files("btrfs"))
		files.remove(module_files("lvm2"))
		files.remove(docs_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	else
		files.keep(module_files(sub))
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests (as Arch Linux runs them), then the staged
		-- files.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			# Its help needs the daemon; without a command it lists them.
			{ "$ROOT/usr/bin/udisksctl" 2>&1 || true; } | grep -q 'mount'
			test -x "$ROOT/usr/lib/udisks2/udisksd"
			test -f "$ROOT/usr/lib/systemd/system/udisks2.service"
			test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.UDisks2.conf"
			ls "$ROOT"/usr/lib/udev/rules.d/*udisks2*.rules >/dev/null
			test -s "$ROOT/usr/lib/girepository-1.0/UDisks-2.0.typelib"
			ls "$ROOT"/usr/share/man/man1/udisksctl.1* >/dev/null
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" udisks2
		]],
		btrfs = [[test -e "$ROOT/usr/lib/udisks2/modules/libudisks2_btrfs.so"]],
		lvm2 = [[test -e "$ROOT/usr/lib/udisks2/modules/libudisks2_lvm2.so"]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/udisks2"]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
