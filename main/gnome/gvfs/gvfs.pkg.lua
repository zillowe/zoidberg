local version = ZOI.VERSION or "1.62.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "c7ae140ea4492b980bdef48147a10421ffa6087ce0126407fa4d8e0f26ee79a45b90c762d4920bbbbc74d816a50d58aada2bc37d3314990c86dcc9eaebcb917d"
local series = version:match("^(%d+%.%d+)")

-- GIO's virtual filesystem (the gvfsd daemons behind Files, file choosers
-- and every GIO program), as Arch Linux builds it, with every backend Arch
-- builds: the admin (polkit), burn, CD audio (libcdio-paranoia), computer,
-- FTP, HTTP, localtest, network, recent, SFTP (OpenSSH), trash backends,
-- Blu-ray metadata (libbluray), archive mounts through libarchive, the FUSE
-- bridge (fuse3), the UDisks2 volume monitor, keyring passwords (libsecret)
-- and GCR 4 certificate prompts, plus the optional backends split as Arch
-- does: Apple devices (AFC), DNS-SD and WebDAV (Avahi, libsoup), GNOME
-- Online Accounts, digital cameras (gphoto2), MTP, NFS (libnfs), OneDrive
-- (msgraph), SMB (Samba's client library) and WS-Discovery (wsdd). Arch's
-- Google backend is gone upstream (no libgdata), as in Arch. The manual
-- pages are built (-Dman=true). Upstream's tests run in test() as Arch Linux
-- runs them. As Arch's gvfs-nfs.install, gvfsd-nfs gets
-- cap_net_bind_service (privileged source ports) from the hooks below.
-- Arch's pacman hook restarting gvfsd after upgrades is not carried.
-- Split as Arch Linux's pkgbase (Arch's package names in brackets):
--   main:     the daemons, core backends and volume monitors [gvfs]
--   afc:      [gvfs-afc]       dnssd: [gvfs-dnssd]   goa: [gvfs-goa]
--   gphoto2:  [gvfs-gphoto2]   mtp:   [gvfs-mtp]     nfs: [gvfs-nfs]
--   onedrive: [gvfs-onedrive]  smb:   [gvfs-smb]     wsdd: [gvfs-wsdd]

metadata({
	name = "gvfs",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Virtual filesystem implementation for GIO",
	website = "https://gitlab.gnome.org/GNOME/gvfs",
	git = "https://gitlab.gnome.org/GNOME/gvfs",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gvfs",
	},
	sub_packages = { "main", "afc", "dnssd", "goa", "gphoto2", "mtp", "nfs", "onedrive", "smb", "wsdd" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		afc = {},
		dnssd = {},
		goa = {},
		gphoto2 = {},
		mtp = {},
		nfs = {},
		onedrive = {},
		smb = {},
		wsdd = {},
	},
	sub_provides = {
		main = {},
		afc = {},
		dnssd = {},
		goa = {},
		gphoto2 = {},
		mtp = {},
		nfs = {},
		onedrive = {},
		smb = {},
		wsdd = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = { hints = { dnf = "gvfs", pacman = "gvfs", apt = "gvfs" } },
		afc = { hints = { dnf = "gvfs-afc", pacman = "gvfs-afc", apt = "gvfs-backends" } },
		dnssd = { hints = { dnf = "gvfs", pacman = "gvfs-dnssd", apt = "gvfs-backends" } },
		goa = { hints = { dnf = "gvfs-goa", pacman = "gvfs-goa", apt = "gvfs-backends" } },
		gphoto2 = { hints = { dnf = "gvfs-gphoto2", pacman = "gvfs-gphoto2", apt = "gvfs-backends" } },
		mtp = { hints = { dnf = "gvfs-mtp", pacman = "gvfs-mtp", apt = "gvfs-backends" } },
		nfs = { hints = { dnf = "gvfs-nfs", pacman = "gvfs-nfs", apt = "gvfs-backends" } },
		onedrive = { hints = { dnf = "gvfs-goa", pacman = "gvfs-onedrive", apt = "gvfs-backends" } },
		smb = { hints = { dnf = "gvfs-smb", pacman = "gvfs-smb", apt = "gvfs-backends" } },
		wsdd = { hints = { dnf = "gvfs-smb", pacman = "gvfs-wsdd", apt = "gvfs-backends" } },
	},
	tags = { "c", "gnome", "filesystem", "gio", "daemon" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gvfs/" .. series .. "/gvfs-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gvfs/" .. series .. "/gvfs-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/docbook-xsl",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libarchive",
					"zoi:@core/libbluray:dev",
					"zoi:@core/libgcrypt",
					"zoi:@core/libgudev",
					"zoi:@core/libsecret",
					"zoi:@core/libusb",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssh",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@main/avahi:dev",
					"zoi:@main/gnome/gcr-4:dev",
					"zoi:@main/gnome/gnome-online-accounts:dev",
					"zoi:@main/gnome/msgraph:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/libcdio-paranoia:dev",
					"zoi:@main/libcdio:dev",
					"zoi:@main/libgphoto2:dev",
					"zoi:@main/libimobiledevice:dev",
					"zoi:@main/libmtp:dev",
					"zoi:@main/libnfs:dev",
					"zoi:@main/libplist:dev",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/samba:smbclient",
					"zoi:@main/udisks2",
					"zoi:@main/wsdd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fuse3",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libarchive",
					"zoi:@core/libbluray",
					"zoi:@core/libgcrypt",
					"zoi:@core/libgudev",
					"zoi:@core/libsecret",
					"zoi:@core/polkit",
					-- Finding the processes blocking an unmount.
					"zoi:@core/lsof",
					"zoi:@core/procps-ng",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@main/dconf",
					"zoi:@main/gnome/gcr-4",
					"zoi:@main/gsettings-desktop-schemas",
					"zoi:@main/libcdio",
					"zoi:@main/libcdio-paranoia",
					"zoi:@main/libsoup3",
					"zoi:@main/udisks2",
				},
				optional = {
					"zoi:@main/gnome/gvfs:afc",
					"zoi:@main/gnome/gvfs:dnssd",
					"zoi:@main/gnome/gvfs:goa",
					"zoi:@main/gnome/gvfs:gphoto2",
					"zoi:@main/gnome/gvfs:mtp",
					"zoi:@main/gnome/gvfs:nfs",
					"zoi:@main/gnome/gvfs:onedrive",
					"zoi:@main/gnome/gvfs:smb",
					"zoi:@main/gnome/gvfs:wsdd",
				},
			},
			afc = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gvfs",
					"zoi:@main/libimobiledevice",
					"zoi:@main/libplist",
					"zoi:@main/usbmuxd",
				},
			},
			dnssd = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@main/avahi",
					"zoi:@main/dconf",
					"zoi:@main/gnome/gvfs",
					"zoi:@main/libsoup3",
				},
			},
			goa = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gnome-online-accounts:libgoa",
					"zoi:@main/gnome/gvfs",
				},
			},
			gphoto2 = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libgudev",
					"zoi:@main/gnome/gvfs",
					"zoi:@main/libgphoto2",
				},
			},
			mtp = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libgudev",
					"zoi:@core/libusb",
					"zoi:@main/gnome/gvfs",
					"zoi:@main/libmtp",
				},
			},
			nfs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libcap",
					"zoi:@main/gnome/gvfs",
					"zoi:@main/libnfs",
				},
			},
			onedrive = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gnome-online-accounts:libgoa",
					"zoi:@main/gnome/gvfs:goa",
					"zoi:@main/gnome/msgraph",
				},
			},
			smb = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/dconf",
					"zoi:@main/gnome/gvfs",
					"zoi:@main/samba:smbclient",
				},
			},
			wsdd = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/dconf",
					"zoi:@main/gnome/gvfs",
					"zoi:@main/wsdd",
				},
			},
		},
	},
})

-- As Arch Linux's gvfs-nfs.install.
local nfs_helper = "/usr/lib/gvfsd-nfs"
local nfs_caps = "[ ! -e " .. nfs_helper .. " ] || setcap cap_net_bind_service=+ep " .. nfs_helper
hooks({
	post_install = { nfs_caps },
	post_upgrade = { nfs_caps },
})

local src = "gvfs-" .. version
local backend_files = {
	afc = {
		"usr/lib/gvfs-afc-volume-monitor",
		"usr/lib/gvfsd-afc",
		"usr/lib/systemd/user/gvfs-afc-volume-monitor.service",
		"usr/share/dbus-1/services/org.gtk.vfs.AfcVolumeMonitor.service",
		"usr/share/gvfs/mounts/afc.mount",
		"usr/share/gvfs/remote-volume-monitors/afc.monitor",
	},
	dnssd = {
		"usr/lib/gvfsd-dav",
		"usr/lib/gvfsd-dnssd",
		"usr/share/GConf/gsettings/gvfs-dns-sd.convert",
		"usr/share/glib-2.0/schemas/org.gnome.system.dns_sd.gschema.xml",
		"usr/share/gvfs/mounts/dav+sd.mount",
		"usr/share/gvfs/mounts/dav.mount",
		"usr/share/gvfs/mounts/dns-sd.mount",
	},
	goa = {
		"usr/lib/gvfs-goa-volume-monitor",
		"usr/lib/systemd/user/gvfs-goa-volume-monitor.service",
		"usr/share/dbus-1/services/org.gtk.vfs.GoaVolumeMonitor.service",
		"usr/share/gvfs/remote-volume-monitors/goa.monitor",
	},
	gphoto2 = {
		"usr/lib/gvfs-gphoto2-volume-monitor",
		"usr/lib/gvfsd-gphoto2",
		"usr/lib/systemd/user/gvfs-gphoto2-volume-monitor.service",
		"usr/share/dbus-1/services/org.gtk.vfs.GPhoto2VolumeMonitor.service",
		"usr/share/gvfs/mounts/gphoto2.mount",
		"usr/share/gvfs/remote-volume-monitors/gphoto2.monitor",
	},
	mtp = {
		"usr/lib/gvfs-mtp-volume-monitor",
		"usr/lib/gvfsd-mtp",
		"usr/lib/systemd/user/gvfs-mtp-volume-monitor.service",
		"usr/share/dbus-1/services/org.gtk.vfs.MTPVolumeMonitor.service",
		"usr/share/gvfs/mounts/mtp.mount",
		"usr/share/gvfs/remote-volume-monitors/mtp.monitor",
	},
	nfs = {
		"usr/lib/gvfsd-nfs",
		"usr/share/gvfs/mounts/nfs.mount",
	},
	onedrive = {
		"usr/lib/gvfsd-onedrive",
		"usr/share/gvfs/mounts/onedrive.mount",
	},
	smb = {
		"usr/lib/gvfsd-smb",
		"usr/lib/gvfsd-smb-browse",
		"usr/share/GConf/gsettings/gvfs-smb.convert",
		"usr/share/glib-2.0/schemas/org.gnome.system.smb.gschema.xml",
		"usr/share/gvfs/mounts/smb-browse.mount",
		"usr/share/gvfs/mounts/smb.mount",
	},
	wsdd = {
		"usr/lib/gvfsd-wsdd",
		"usr/share/glib-2.0/schemas/org.gnome.system.wsdd.gschema.xml",
		"usr/share/gvfs/mounts/wsdd.mount",
	},
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dman=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		for _, list in pairs(backend_files) do
			files.remove(list)
		end
	else
		files.keep(backend_files[sub])
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests, as Arch Linux runs them, then the staged
		-- daemons, core backends and the UDisks2 monitor.
		sh.run([[
			meson test -C build --print-errorlogs
			for d in gvfsd gvfsd-fuse gvfsd-metadata gvfsd-trash gvfsd-sftp \
				gvfsd-admin gvfsd-cdda gvfsd-http gvfs-udisks2-volume-monitor; do
				test -x "$ROOT/usr/lib/$d"
			done
			test -e "$ROOT/usr/lib/gio/modules/libgioremote-volume-monitor.so"
			ls "$ROOT"/usr/lib/gvfs/libgvfscommon.so >/dev/null
			ls "$ROOT"/usr/share/man/man1/gvfsd.1* >/dev/null
			if test -e "$ROOT/usr/lib/gvfsd-smb"; then exit 1; fi
		]])
	else
		-- Every file of the backend is staged.
		for _, f in ipairs(backend_files[sub]) do
			sh.run([[test -e "$ROOT/$F"]], { F = f })
		end
	end
	return true
end
