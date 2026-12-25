local version = ZOI.VERSION or "11.1.4"
local sh = REQUIRE("sh")
local once = REQUIRE("once")
-- QEMU's release tarball, pinned by hash, which matches Alpine Linux's
-- APKBUILD and Arch Linux's PKGBUILD (sha512), as @core/qemu-guest-agent's.
-- Upstream signs its tarballs (Michael Roth,
-- CEACC9E15534EBABB82D3FA03353C9CEF108B584, as Arch Linux checks them) but
-- publishes the key only on key servers, so the signature is not checked.
local sha512 =
	"40102a009a539f9e7836d7aa9d26a2b31bd796531fd684fc9d8a88aee1cfe3f4ed50e43c4e9fa5968465e3762fbc3e7e946120b4471c32a5941fdd224368cc6b"

-- The QEMU machine emulator and virtualizer, built as Arch Linux builds it
-- (modules, TPM, user networking with libslirp, coroutines with ucontext,
-- the manual pages and HTML manual with Sphinx) and split as Arch's qemu-*
-- packages, in one recipe. The system emulators for x86 (x86_64 and i386)
-- and aarch64 are built on every host, so either architecture's guests run
-- on either. Differences from Arch Linux:
--   * Only those targets, no user-mode emulators (qemu-user, its static and
--     binfmt variants) and no other architectures' firmware.
--   * The displays are VNC, curses, GTK 3 (with VTE consoles), SDL (through
--     @core/sdl2-compat, with @core/sdl2_image), OpenGL, EGL headless, the
--     D-Bus display and SPICE (@main/spice, with the QXL device and the
--     spice chardevs), with ALSA, JACK, OSS, PulseAudio, PipeWire, SDL,
--     SPICE and D-Bus audio. The virtio-gpu GL devices and vhost-user-gpu
--     run on @main/virglrenderer; USB redirection (@main/usbredir) and the
--     USB smartcard (@main/libcacard) are built. The GTK, SDL, D-Bus and
--     SPICE displays load ui-opengl (QEMU's module dependencies), so their
--     sub-packages require it.
--   * Snappy migration compression (@core/snappy) and the NFS block driver
--     (@main/libnfs) are built, as Arch Linux, and so is Capstone
--     (@main/capstone: disassembly in the monitor and the TCG logs), as
--     are, as Arch Linux, VDE networking (@core/vde2), the AF_XDP network
--     backend (libxdp from @core/xdp-tools), the iSCSI block driver
--     (@core/libiscsi, the block-iscsi module) and qemu-pr-helper's
--     multipath support (@core/multipath-tools). Not built for lack of
--     libraries in Zoidberg: the virtio-gpu rutabaga devices
--     (rutabaga-ffi) and libpmem.
--   * The guest agent is @core/qemu-guest-agent.
--   * The x86 firmware images (kvmvapic, linuxboot_dma, multiboot_dma, pvh)
--     are part of system-x86 rather than a firmware package.
-- QEMU's tarball carries prebuilt firmware, which is not shipped: the BIOS
-- and VGA BIOS images are @core/seabios's and the UEFI images and
-- descriptors @core/edk2-ovmf's (as Arch Linux does); the network card
-- ROMs (pxe-*.rom, efi-*.rom) are @core/ipxe:qemu's, linked into
-- /usr/share/qemu (as Fedora uses ipxe-roms-qemu); those of architectures
-- not built are removed. The x86 option ROMs are rebuilt from source when
-- the build finds an x86 compiler for them (QEMU's pc-bios/optionrom).
-- qboot.rom is not shipped: qboot has never made a release (no snapshots in
-- core). The microvm machine's default firmware is SeaBIOS's
-- bios-microvm.bin; qboot only runs with -bios pointing at a qboot image
-- from elsewhere.
--
-- Sub-packages (main is Arch's qemu-common):
--   main:              qemu-bridge-helper, keymaps, the links to the network
--                      card ROMs, configuration, the qemu user and manual
--                      pages
--   system-x86:        qemu-system-x86_64, qemu-system-i386 and x86 ROMs
--   system-aarch64:    qemu-system-aarch64
--   img:               qemu-img, qemu-io, qemu-nbd, qemu-storage-daemon
--   tools:             elf2dmp, qemu-edid, qemu-keymap and the trace tools
--   pr-helper:         qemu-pr-helper and its systemd units
--   vhost-user-gpu:    the vhost-user virtio-gpu backend and its descriptor
--   docs:              the HTML manual
--   audio-alsa, audio-dbus, audio-jack, audio-oss, audio-pa,
--   audio-pipewire, audio-sdl, audio-spice, block-curl, block-dmg,
--   block-iscsi, block-nfs, block-ssh, chardev-baum, chardev-spice,
--   hw-display-qxl, hw-display-virtio (Arch's virtio-gpu, -gpu-pci and -vga),
--   hw-display-virtio-gl (Arch's virtio-gpu-gl, -gpu-pci-gl and -vga-gl),
--   hw-uefi-vars, hw-usb-host, hw-usb-redirect, hw-usb-smartcard,
--   ui-curses, ui-dbus, ui-egl-headless, ui-gtk, ui-opengl, ui-sdl,
--   ui-spice-app, ui-spice-core: the modules, each with its libraries.

local module_subs = {
	["audio-alsa"] = { "usr/lib/qemu/audio-alsa.so" },
	["audio-dbus"] = { "usr/lib/qemu/audio-dbus.so" },
	["audio-jack"] = { "usr/lib/qemu/audio-jack.so" },
	["audio-oss"] = { "usr/lib/qemu/audio-oss.so" },
	["audio-pa"] = { "usr/lib/qemu/audio-pa.so" },
	["audio-pipewire"] = { "usr/lib/qemu/audio-pipewire.so" },
	["audio-sdl"] = { "usr/lib/qemu/audio-sdl.so" },
	["audio-spice"] = { "usr/lib/qemu/audio-spice.so" },
	["block-curl"] = { "usr/lib/qemu/block-curl.so" },
	["block-dmg"] = { "usr/lib/qemu/block-dmg*.so" },
	["block-iscsi"] = { "usr/lib/qemu/block-iscsi.so" },
	["block-nfs"] = { "usr/lib/qemu/block-nfs.so" },
	["block-ssh"] = { "usr/lib/qemu/block-ssh.so" },
	["chardev-baum"] = { "usr/lib/qemu/chardev-baum.so" },
	["chardev-spice"] = { "usr/lib/qemu/chardev-spice.so" },
	["hw-display-qxl"] = { "usr/lib/qemu/hw-display-qxl.so" },
	["hw-display-virtio"] = {
		"usr/lib/qemu/hw-display-virtio-gpu.so",
		"usr/lib/qemu/hw-display-virtio-gpu-pci.so",
		"usr/lib/qemu/hw-display-virtio-vga.so",
	},
	["hw-display-virtio-gl"] = {
		"usr/lib/qemu/hw-display-virtio-gpu-gl.so",
		"usr/lib/qemu/hw-display-virtio-gpu-pci-gl.so",
		"usr/lib/qemu/hw-display-virtio-vga-gl.so",
	},
	["hw-uefi-vars"] = { "usr/lib/qemu/hw-uefi-vars.so" },
	["hw-usb-host"] = { "usr/lib/qemu/hw-usb-host.so" },
	["hw-usb-redirect"] = { "usr/lib/qemu/hw-usb-redirect.so" },
	["hw-usb-smartcard"] = { "usr/lib/qemu/hw-usb-smartcard.so" },
	["ui-curses"] = { "usr/lib/qemu/ui-curses.so" },
	["ui-dbus"] = { "usr/lib/qemu/ui-dbus.so" },
	["ui-egl-headless"] = { "usr/lib/qemu/ui-egl-headless.so" },
	["ui-gtk"] = { "usr/lib/qemu/ui-gtk.so" },
	["ui-opengl"] = { "usr/lib/qemu/ui-opengl.so" },
	["ui-sdl"] = { "usr/lib/qemu/ui-sdl.so" },
	["ui-spice-app"] = { "usr/lib/qemu/ui-spice-app.so" },
	["ui-spice-core"] = { "usr/lib/qemu/ui-spice-core.so" },
}

-- A library each module links, which test() checks (Arch Linux's
-- dependencies of its qemu-* module packages). Of hw-display-virtio-gl,
-- only virtio-gpu-gl links virglrenderer (test() checks it).
-- ui-egl-headless leaves OpenGL to ui-opengl, which it loads.
local module_needs = {
	["audio-pipewire"] = "libpipewire-0.3.so.0",
	["audio-sdl"] = "libSDL2-2.0.so.0",
	["audio-spice"] = "libspice-server.so.1",
	["block-iscsi"] = "libiscsi.so.11",
	["chardev-spice"] = "libspice-server.so.1",
	["hw-display-qxl"] = "libspice-server.so.1",
	["hw-usb-redirect"] = "libusbredirparser.so.1",
	["hw-usb-smartcard"] = "libcacard.so.0",
	["ui-gtk"] = "libgtk-3.so.0",
	["ui-opengl"] = "libepoxy.so.0",
	["ui-sdl"] = "libSDL2_image-2.0.so.0",
	["ui-spice-core"] = "libspice-server.so.1",
}

-- The files of each sub-package but main, which keeps the rest. A path
-- starting with "?" is optional (built only on some hosts).
local split = {
	["system-x86"] = {
		"usr/bin/qemu-system-x86_64",
		"usr/bin/qemu-system-i386",
		"usr/share/qemu/kvmvapic.bin",
		"usr/share/qemu/linuxboot_dma.bin",
		"usr/share/qemu/multiboot_dma.bin",
		"usr/share/qemu/pvh.bin",
		"?usr/bin/qemu-vmsr-helper",
	},
	["system-aarch64"] = { "usr/bin/qemu-system-aarch64" },
	img = {
		"usr/bin/qemu-img",
		"usr/bin/qemu-io",
		"usr/bin/qemu-nbd",
		"usr/bin/qemu-storage-daemon",
		"usr/share/man/man1/qemu-img.1*",
		"usr/share/man/man1/qemu-storage-daemon.1*",
		"usr/share/man/man7/qemu-storage-daemon-qmp-ref.7*",
		"usr/share/man/man8/qemu-nbd.8*",
	},
	tools = {
		"?usr/bin/elf2dmp",
		"usr/bin/qemu-edid",
		"usr/bin/qemu-keymap",
		"usr/share/qemu/trace-events-all",
		"usr/share/qemu/tracetool",
		"usr/share/qemu/dump-guest-memory.py",
		"usr/share/qemu/simpletrace.py",
	},
	["pr-helper"] = {
		"usr/bin/qemu-pr-helper",
		"usr/share/man/man8/qemu-pr-helper.8*",
		"usr/lib/systemd/system/qemu-pr-helper.service",
		"usr/lib/systemd/system/qemu-pr-helper.socket",
	},
	["vhost-user-gpu"] = {
		"usr/lib/qemu/vhost-user-gpu",
		"usr/share/qemu/vhost-user/50-qemu-gpu.json",
	},
	docs = { "usr/share/doc/qemu" },
}
for name, paths in pairs(module_subs) do
	split[name] = paths
end

local sub_names = { "main", "system-x86", "system-aarch64", "img", "tools", "pr-helper", "vhost-user-gpu", "docs" }
local module_names = {}
for name in pairs(module_subs) do
	table.insert(module_names, name)
end
table.sort(module_names)
for _, name in ipairs(module_names) do
	table.insert(sub_names, name)
end

--- A table with an empty list for every sub-package, and `values`.
local function per_sub(values)
	local t = {}
	for _, name in ipairs(sub_names) do
		t[name] = values[name] or {}
	end
	return t
end

metadata({
	name = "qemu",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true, exclude = { "usr/share/qemu/**" } },
	description = "A generic and open source machine emulator and virtualizer",
	website = "https://www.qemu.org/",
	git = "https://gitlab.com/qemu-project/qemu",
	-- The licenses of what is built (Arch Linux lists those of every
	-- target).
	license = "GPL-2.0-only AND GPL-2.0-or-later AND LGPL-2.1-or-later AND BSD-2-Clause AND BSD-3-Clause AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Fabrice Bellard and the QEMU contributors",
		website = "https://www.qemu.org/",
	},
	sub_packages = sub_names,
	main_subs = { "main", "system-x86", "system-aarch64", "img" },
	sub_bins = per_sub({
		["system-x86"] = { "qemu-system-i386", "qemu-system-x86_64" },
		["system-aarch64"] = { "qemu-system-aarch64" },
		img = { "qemu-img", "qemu-io", "qemu-nbd", "qemu-storage-daemon" },
		tools = { "qemu-edid", "qemu-keymap" },
		["pr-helper"] = { "qemu-pr-helper" },
	}),
	sub_provides = per_sub({}),
	sub_backup = per_sub({
		main = {
			"${usrroot}/etc/qemu/bridge.conf",
			"${usrroot}/etc/sasl2/qemu.conf",
		},
	}),
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Three system emulators, the modules and the manual: over an hour on
		-- the default 2 vCPUs.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		["system-x86"] = {
			commands = { "qemu-system-x86_64" },
			hints = { dnf = "qemu-system-x86-core", pacman = "qemu-system-x86", apt = "qemu-system-x86" },
		},
		["system-aarch64"] = {
			commands = { "qemu-system-aarch64" },
			hints = { dnf = "qemu-system-aarch64-core", pacman = "qemu-system-aarch64", apt = "qemu-system-arm" },
		},
		img = {
			commands = { "qemu-img" },
			hints = { dnf = "qemu-img", pacman = "qemu-img", apt = "qemu-utils" },
		},
	},
	tags = { "c", "emulator", "virtualization", "kvm", "qemu" },
	sources = {
		{
			url = "https://download.qemu.org/qemu-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

-- What the emulators link (Arch Linux's _qemu_system_deps, for what is
-- built).
local system_deps = {
	"zoi:@core/cyrus-sasl:libs",
	"zoi:@core/dtc",
	"zoi:@core/fuse3",
	"zoi:@core/gcc:libgcc",
	"zoi:@core/glib2",
	"zoi:@core/glibc",
	"zoi:@core/gnutls",
	"zoi:@core/keyutils",
	"zoi:@core/libaio",
	"zoi:@core/libbpf",
	"zoi:@core/libcap-ng",
	"zoi:@core/libjpeg-turbo",
	"zoi:@core/libpng",
	"zoi:@core/libseccomp",
	"zoi:@core/libslirp",
	"zoi:@core/liburing",
	"zoi:@core/lzo",
	"zoi:@core/numactl",
	"zoi:@core/pam",
	"zoi:@core/pixman",
	"zoi:@core/qemu:main",
	"zoi:@core/rdma-core:libs",
	"zoi:@core/snappy",
	"zoi:@core/systemd:libs",
	"zoi:@core/vde2",
	"zoi:@core/xdp-tools:libxdp",
	"zoi:@core/zlib",
	"zoi:@core/zstd",
	"zoi:@main/capstone",
}

--- `extra` after the system dependencies.
local function with_system_deps(extra)
	local deps = {}
	for _, d in ipairs(system_deps) do
		table.insert(deps, d)
	end
	for _, d in ipairs(extra) do
		table.insert(deps, d)
	end
	return deps
end

local module_deps = {
	["audio-alsa"] = { "zoi:@core/alsa/lib" },
	["audio-dbus"] = { "zoi:@core/glib2", "zoi:@core/qemu:ui-dbus" },
	["audio-jack"] = { "zoi:@core/jack2" },
	["audio-oss"] = {},
	["audio-pa"] = { "zoi:@core/pulseaudio:libs" },
	["audio-pipewire"] = { "zoi:@main/pipewire:libs" },
	["audio-sdl"] = { "zoi:@core/sdl2-compat" },
	["audio-spice"] = { "zoi:@core/qemu:ui-spice-core", "zoi:@main/spice" },
	["block-curl"] = { "zoi:@core/curl" },
	["block-dmg"] = { "zoi:@core/bzip2" },
	["block-iscsi"] = { "zoi:@core/gcc:libgcc", "zoi:@core/libiscsi" },
	["block-nfs"] = { "zoi:@core/gcc:libgcc", "zoi:@main/libnfs" },
	["block-ssh"] = { "zoi:@core/libssh" },
	["chardev-baum"] = { "zoi:@core/brltty" },
	["chardev-spice"] = { "zoi:@core/qemu:ui-spice-core", "zoi:@main/spice" },
	["hw-display-qxl"] = {
		"zoi:@core/gcc:libgcc",
		"zoi:@core/pixman",
		"zoi:@core/qemu:ui-spice-core",
		"zoi:@main/spice",
	},
	["hw-display-virtio"] = { "zoi:@core/pixman" },
	-- the GL devices extend the plain ones (QEMU's module dependencies)
	["hw-display-virtio-gl"] = {
		"zoi:@core/gcc:libgcc",
		"zoi:@core/qemu:hw-display-virtio",
		"zoi:@main/virglrenderer",
	},
	["hw-uefi-vars"] = { "zoi:@core/gnutls" },
	["hw-usb-host"] = { "zoi:@core/libusb" },
	["hw-usb-redirect"] = { "zoi:@core/gcc:libgcc", "zoi:@main/usbredir" },
	["hw-usb-smartcard"] = { "zoi:@core/gcc:libgcc", "zoi:@core/glib2", "zoi:@main/libcacard" },
	["ui-curses"] = { "zoi:@core/ncurses" },
	["ui-dbus"] = {
		"zoi:@core/glib2",
		"zoi:@core/libdrm",
		"zoi:@core/pixman",
		"zoi:@core/qemu:ui-opengl",
		"zoi:@main/libepoxy",
		"zoi:@main/mesa",
	},
	["ui-egl-headless"] = {
		"zoi:@core/pixman",
		"zoi:@core/qemu:ui-opengl",
		"zoi:@main/libepoxy",
		"zoi:@main/mesa",
	},
	["ui-gtk"] = {
		"zoi:@core/glib2",
		"zoi:@core/pixman",
		"zoi:@core/qemu:ui-opengl",
		"zoi:@core/xorg/libx11",
		"zoi:@main/cairo",
		"zoi:@main/gdk-pixbuf2",
		"zoi:@main/gnome/gtk3",
		"zoi:@main/gnome/vte:gtk3",
		"zoi:@main/libepoxy",
		"zoi:@main/mesa",
	},
	["ui-opengl"] = {
		"zoi:@core/pixman",
		"zoi:@main/libepoxy",
		"zoi:@main/mesa",
	},
	["ui-sdl"] = {
		"zoi:@core/glib2",
		"zoi:@core/pixman",
		"zoi:@core/qemu:ui-opengl",
		"zoi:@core/sdl2-compat",
		"zoi:@core/sdl2_image",
		"zoi:@core/xorg/libx11",
		"zoi:@main/libepoxy",
	},
	["ui-spice-app"] = {
		"zoi:@core/glib2",
		"zoi:@core/qemu:chardev-spice",
		"zoi:@core/qemu:ui-spice-core",
	},
	["ui-spice-core"] = {
		"zoi:@core/gcc:libgcc",
		"zoi:@core/pixman",
		"zoi:@core/qemu:ui-opengl",
		"zoi:@main/spice",
	},
}

local runtime = {
	main = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/libcap-ng",
		},
	},
	["system-x86"] = {
		required = with_system_deps({
			"zoi:@core/edk2-ovmf",
			"zoi:@core/ipxe:qemu",
			"zoi:@core/seabios",
		}),
	},
	["system-aarch64"] = {
		required = with_system_deps({
			"zoi:@core/edk2-ovmf:aarch64",
			-- virtio-net-pci and the other PCI cards load them here too
			"zoi:@core/ipxe:qemu",
		}),
	},
	img = {
		required = {
			"zoi:@core/fuse3",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@core/libaio",
			"zoi:@core/liburing",
			"zoi:@core/numactl",
			"zoi:@core/pam",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
	tools = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libxkbcommon",
			"zoi:@core/python",
			"zoi:@core/qemu:main",
		},
	},
	["pr-helper"] = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@core/libcap-ng",
			"zoi:@core/liburing",
			"zoi:@core/multipath-tools",
			"zoi:@core/numactl",
			"zoi:@core/pam",
			"zoi:@core/qemu:main",
			"zoi:@core/systemd:libs",
		},
	},
	["vhost-user-gpu"] = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/numactl",
			"zoi:@core/pixman",
			"zoi:@core/qemu:main",
			"zoi:@main/libepoxy",
			"zoi:@main/mesa",
			"zoi:@main/virglrenderer",
		},
	},
	docs = {},
}
for name, deps in pairs(module_deps) do
	local required = { "zoi:@core/glibc", "zoi:@core/qemu:main" }
	for _, d in ipairs(deps) do
		table.insert(required, d)
	end
	runtime[name] = { required = required }
end

dependencies({
	build = {
		types = {
			source = {
				-- QEMU's configure sets up a Python virtual environment that
				-- installs its own Python package with pip (Zoidberg's
				-- Python is built without ensurepip), so pip, setuptools and
				-- wheel must be installed.
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/attr:dev",
					"zoi:@core/bash",
					"zoi:@core/brltty",
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/cyrus-sasl",
					"zoi:@core/dtc:dev",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnutls",
					"zoi:@core/jack2:dev",
					"zoi:@core/keyutils",
					"zoi:@core/libaio",
					"zoi:@core/libbpf",
					"zoi:@core/libcap-ng",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libseccomp",
					"zoi:@core/libslirp:dev",
					"zoi:@core/libssh",
					"zoi:@core/liburing",
					"zoi:@core/libusb",
					"zoi:@core/libxkbcommon",
					"zoi:@core/linux/api-headers",
					"zoi:@core/lzo",
					"zoi:@core/make",
					"zoi:@core/meson",
					"zoi:@core/ncurses",
					"zoi:@core/ninja",
					"zoi:@core/numactl",
					"zoi:@core/pam",
					"zoi:@core/perl",
					"zoi:@core/pixman:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/python/pip",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/sphinx",
					"zoi:@core/python/sphinx-rtd-theme",
					"zoi:@core/python/wheel",
					"zoi:@core/rdma-core:dev",
					"zoi:@core/sdl2-compat:dev",
					"zoi:@core/sdl2_image:dev",
					-- the BIOS the test's x86 machine starts with
					"zoi:@core/seabios",
					"zoi:@core/snappy:dev",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					-- the graphical displays and PipeWire audio
					"zoi:@core/libdrm",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/vte:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
					"zoi:@main/pipewire:dev",
					-- the NFS and iSCSI block drivers
					"zoi:@main/libnfs:dev",
					"zoi:@core/libiscsi",
					-- VDE and AF_XDP networking, multipath for qemu-pr-helper
					"zoi:@core/vde2",
					"zoi:@core/xdp-tools:libxdp",
					"zoi:@core/multipath-tools",
					"zoi:@core/lvm2:device-mapper",
					-- SPICE, virglrenderer, USB redirection and smartcards
					"zoi:@main/libcacard:dev",
					"zoi:@main/spice/protocol",
					"zoi:@main/spice:dev",
					"zoi:@main/usbredir:dev",
					"zoi:@main/virglrenderer:dev",
					-- disassembly in the monitor
					"zoi:@main/capstone",
				},
			},
		},
	},
	runtime = {
		sub_packages = runtime,
	},
})

local src = "qemu-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the helper sockets start with sockets.target.
		sh.run(
			[[sed -e 's/multi-user.target/sockets.target/g' -i "$SRC"/contrib/systemd/*.socket]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's options (see above for what is left out).
		-- --disable-download: everything comes from the tarball (the Meson
		-- wheels it bundles) and the system's Python packages. make (rather
		-- than ninja alone) also builds the x86 option ROMs when configure
		-- found a compiler for them.
		sh.run(
			[[
			mkdir -p build
			cd build
			"../$SRC/configure" \
				--prefix=/usr \
				--sysconfdir=/etc \
				--libexecdir=/usr/lib/qemu \
				--localstatedir=/var \
				--docdir=/usr/share/doc/qemu \
				--target-list=x86_64-softmmu,i386-softmmu,aarch64-softmmu \
				--disable-download \
				--disable-werror \
				--enable-docs \
				--enable-modules \
				--enable-slirp \
				--enable-tpm \
				--enable-fdt=system \
				--enable-pixman \
				--enable-kvm \
				--enable-vnc \
				--enable-vnc-jpeg \
				--enable-vnc-sasl \
				--enable-png \
				--enable-curses \
				--enable-alsa \
				--enable-jack \
				--enable-oss \
				--enable-pa \
				--enable-attr \
				--enable-virtfs \
				--enable-brlapi \
				--enable-bpf \
				--enable-cap-ng \
				--enable-curl \
				--enable-fuse \
				--enable-gnutls \
				--enable-libkeyutils \
				--enable-libssh \
				--enable-libudev \
				--enable-libusb \
				--enable-linux-aio \
				--enable-linux-io-uring \
				--enable-lzo \
				--enable-numa \
				--enable-rdma \
				--enable-seccomp \
				--enable-xkbcommon \
				--enable-zstd \
				--enable-auth-pam \
				--disable-guest-agent \
				--enable-gtk \
				--enable-vte \
				--enable-sdl \
				--enable-sdl-image \
				--enable-opengl \
				--enable-dbus-display \
				--enable-pipewire \
				--enable-virglrenderer \
				--enable-spice \
				--enable-spice-protocol \
				--enable-capstone \
				--enable-snappy \
				--enable-vde \
				--enable-libiscsi \
				--enable-libnfs \
				--enable-smartcard \
				--enable-usb-redir \
				--disable-rutabaga-gfx \
				--enable-af-xdp \
				--disable-libpmem \
				--disable-libdaxctl \
				--enable-mpath \
				--disable-rbd \
				--disable-valgrind \
				--smbd=/usr/bin/smbd \
				--with-coroutine=ucontext
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

--- Keeps `paths` of the staged root (optional ones when they exist).
local function keep(paths)
	local lines = { [[keep="$(mktemp -d)"]] }
	for _, path in ipairs(paths) do
		local optional = path:sub(1, 1) == "?"
		local p = optional and path:sub(2) or path
		assert(p:match("^[%w%._%+%-/%*]+$"), "qemu: bad path " .. p)
		table.insert(lines, 'for f in "$ROOT"/' .. p .. "; do")
		if optional then
			table.insert(lines, '\t[ -e "$f" ] || continue')
		else
			table.insert(lines, '\t[ -e "$f" ] || { echo "missing: ' .. p .. '" >&2; exit 1; }')
		end
		table.insert(lines, '\trel="${f#"$ROOT"/}"; mkdir -p "$keep/$(dirname "$rel")"; mv "$f" "$keep/$rel"')
		table.insert(lines, "done")
	end
	table.insert(lines, [[find "$ROOT" -mindepth 1 -maxdepth 1 -exec rm -r {} +]])
	table.insert(lines, [[cp -a "$keep"/. "$ROOT"/ && rm -r "$keep"]])
	sh.run(table.concat(lines, "\n"))
end

--- Deletes `paths` of the staged root (all of them optional).
local function remove(paths)
	local lines = {}
	for _, path in ipairs(paths) do
		local p = path:gsub("^%?", "")
		assert(p:match("^[%w%._%+%-/%*]+$"), "qemu: bad path " .. p)
		table.insert(lines, 'rm -rf -- "$ROOT"/' .. p)
	end
	sh.run(table.concat(lines, "\n"))
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		# Quiet: once per sub-package, the lists are more than a CI log takes.
		meson install -C build --quiet --destdir "$ROOT"
		find "$ROOT" -name .buildinfo -delete
		# Installed with the main package's directory, made at run time.
		rm -rf "$ROOT/var"

		cd "$ROOT/usr/share/qemu"
		# QEMU's prebuilt firmware: the BIOS images are @core/seabios's, the
		# UEFI ones and their descriptors @core/edk2-ovmf's (as Arch Linux);
		# those of other architectures are not shipped.
		rm -f bios*.bin vgabios*.bin edk2-*
		rm -rf firmware dtb
		rm -f openbios-* slof.bin skiboot.lid pnv-pnor.bin s390-ccw.img palcode-clipper \
			u-boot.e500 u-boot-sam460.bin qemu_vga.ndrv hppa-firmware*.img opensbi-*.bin \
			npcm7xx_bootrom.bin npcm8xx_bootrom.bin ast27x0_bootrom.bin vof.bin vof-nvram.bin \
			'QEMU,tcx.bin' 'QEMU,cgthree.bin' qemu-nsis.bmp edk2-licenses.txt qboot.rom
		# The network card ROMs are @core/ipxe:qemu's (as Fedora), linked
		# where QEMU looks for them.
		rm -f pxe-*.rom efi-*.rom
		for name in $NICS; do
			ln -s "../ipxe/qemu/pxe-$name.rom" "pxe-$name.rom"
			ln -s "../ipxe/qemu/efi-$name.rom" "efi-$name.rom"
		done
		# The x86 option ROMs, rebuilt from source when they were built.
		for rom in kvmvapic.bin linuxboot_dma.bin multiboot_dma.bin pvh.bin; do
			if [ -f "$BUILD_ROOT/build/pc-bios/optionrom/$rom" ]; then
				install -m644 "$BUILD_ROOT/build/pc-bios/optionrom/$rom" "$rom"
			fi
		done
		cd - >/dev/null

		# As Arch Linux: the bridge helper's configuration, the SASL
		# configuration, the qemu user (sysusers.d), the setuid bridge helper
		# (FS#32565), the helper units and the trace tools.
		install -Dm644 "$PKGLUADIR/files/bridge.conf" -t "$ROOT/etc/qemu/"
		install -Dm644 "$SRC/qemu.sasl" "$ROOT/etc/sasl2/qemu.conf"
		install -Dm644 "$PKGLUADIR/files/qemu.sysusers" "$ROOT/usr/lib/sysusers.d/qemu.conf"
		chmod u+s "$ROOT/usr/lib/qemu/qemu-bridge-helper"
		install -Dm644 "$SRC"/contrib/systemd/qemu-pr-helper.service \
			"$SRC"/contrib/systemd/qemu-pr-helper.socket -t "$ROOT/usr/lib/systemd/system/"
		install -Dm644 "$SRC/scripts/dump-guest-memory.py" -t "$ROOT/usr/share/qemu/"
		install -Dm755 "$SRC/scripts/simpletrace.py" -t "$ROOT/usr/share/qemu/"
		install -Dm644 "$SRC"/scripts/tracetool/*.py -t "$ROOT/usr/share/qemu/tracetool/"
		install -Dm644 "$SRC"/scripts/tracetool/backend/*.py -t "$ROOT/usr/share/qemu/tracetool/backend/"
		install -Dm644 "$SRC"/scripts/tracetool/format/*.py -t "$ROOT/usr/share/qemu/tracetool/format/"
	]],
		{
			SRC = src,
			BUILD_ROOT = BUILD_DIR,
			-- QEMU's network cards with option ROMs (those it ships).
			NICS = "e1000 e1000e eepro100 ne2k_pci pcnet rtl8139 virtio vmxnet3",
		}
	)

	if sub == "main" then
		local others = {}
		for name, paths in pairs(split) do
			for _, path in ipairs(paths) do
				table.insert(others, path)
			end
			assert(name ~= "main")
		end
		remove(others)
	else
		keep(split[sub])
		-- The system emulators' manual pages are qemu(1), in main.
		local links = {
			["system-x86"] = { "qemu-system-x86_64", "qemu-system-i386" },
			["system-aarch64"] = { "qemu-system-aarch64" },
		}
		if links[sub] then
			sh.run(
				[[
				install -dm755 "$ROOT/usr/share/man/man1"
				for name in $NAMES; do
					ln -s qemu.1 "$ROOT/usr/share/man/man1/$name.1"
				done
			]],
				{ NAMES = table.concat(links[sub], " ") }
			)
		end
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- The emulators create a machine (loading its firmware), stopped
	-- before the first instruction, and report its state on the monitor.
	local checks = {
		main = [[
			test -u "$ROOT/usr/lib/qemu/qemu-bridge-helper"
			test -f "$ROOT/usr/share/qemu/keymaps/en-us"
			ls "$ROOT"/usr/share/man/man1/qemu.1* >/dev/null
			! ls "$ROOT"/usr/share/qemu/bios*.bin 2>/dev/null
			# No prebuilt ROMs: the network card ROMs are links to ipxe's.
			for f in "$ROOT"/usr/share/qemu/pxe-*.rom "$ROOT"/usr/share/qemu/efi-*.rom; do
				test -L "$f"
			done
			test "$(readlink "$ROOT/usr/share/qemu/efi-virtio.rom")" = ../ipxe/qemu/efi-virtio.rom
			! test -e "$ROOT/usr/share/qemu/qboot.rom"
		]],
		["system-x86"] = [[
			q="$ROOT/usr/bin/qemu-system-x86_64"
			"$q" --version | grep -F "$VER"
			readelf -d "$q" | grep -qF '[libsnappy.so.1]'
			readelf -d "$q" | grep -qF '[libcapstone.so.5]'
			readelf -d "$q" | grep -qF '[libvdeplug.so.3]'
			readelf -d "$q" | grep -qF '[libxdp.so.1]'
			"$q" -netdev help | grep -qx 'vde'
			"$q" -netdev help | grep -qx 'af-xdp'
			"$q" -machine help | grep -q '^q35'
			# folders shared with machines: 9p, and virtiofs (@main/virtiofsd)
			"$q" -device help | grep -q '"virtio-9p-pci"'
			"$q" -device help | grep -q '"vhost-user-fs-pci"'
			printf 'info status\nquit\n' | "$q" -M q35 -accel tcg -display none -nodefaults -S \
				-monitor stdio -L "$ROOT/usr/share/qemu" -L /usr/share/qemu | grep -q 'VM status: paused'
			"$ROOT/usr/bin/qemu-system-i386" --version | grep -F "$VER"
		]],
		["system-aarch64"] = [[
			q="$ROOT/usr/bin/qemu-system-aarch64"
			"$q" --version | grep -F "$VER"
			"$q" -machine help | grep -q '^virt'
			printf 'info status\nquit\n' | "$q" -M virt -cpu max -accel tcg -display none -nodefaults -S \
				-monitor stdio | grep -q 'VM status: paused'
		]],
		img = [[
			w="$(mktemp -d "$PWD/qemu-img-test.XXXXXX")"
			"$ROOT/usr/bin/qemu-img" create -f qcow2 "$w/a.qcow2" 64M
			"$ROOT/usr/bin/qemu-io" -c 'write -P 0x5a 0 1M' "$w/a.qcow2"
			"$ROOT/usr/bin/qemu-img" convert -O raw "$w/a.qcow2" "$w/a.raw"
			test "$(head -c 1 "$w/a.raw" | od -An -tx1 | tr -d ' ')" = 5a
			"$ROOT/usr/bin/qemu-img" check "$w/a.qcow2"
			"$ROOT/usr/bin/qemu-img" info "$w/a.qcow2" | grep -q 'virtual size: 64 MiB'
			"$ROOT/usr/bin/qemu-nbd" --version | grep -F "$VER"
			rm -rf "$w"
		]],
		tools = [[
			"$ROOT/usr/bin/qemu-edid" | od -An -tx1 -N8 | grep -q '00 ff ff ff ff ff ff 00'
		]],
		["pr-helper"] = [[
			"$ROOT/usr/bin/qemu-pr-helper" --version | grep -F "$VER"
			readelf -d "$ROOT/usr/bin/qemu-pr-helper" | grep -q 'libmpathpersist'
			grep -q sockets.target "$ROOT/usr/lib/systemd/system/qemu-pr-helper.socket"
		]],
		["vhost-user-gpu"] = [[
			g="$ROOT/usr/lib/qemu/vhost-user-gpu"
			readelf -d "$g" | grep -qF '[libvirglrenderer.so.1]'
			"$g" --help | grep -q -- '--socket-path'
			grep -q '/usr/lib/qemu/vhost-user-gpu' "$ROOT/usr/share/qemu/vhost-user/50-qemu-gpu.json"
		]],
		docs = [[
			test -f "$ROOT/usr/share/doc/qemu/qemu/index.html"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	elseif module_subs[sub] then
		sh.run(
			[[
			for m in $MODULES; do
				for f in "$ROOT"/$m; do
					test -f "$f"
					readelf -d "$f" >/dev/null
					if [ -n "$NEEDS" ]; then
						readelf -d "$f" | grep -qF "[$NEEDS]"
					fi
				done
			done
		]],
			{ MODULES = table.concat(module_subs[sub], " "), NEEDS = module_needs[sub] or "" }
		)
		if sub == "block-nfs" then
			sh.run([[readelf -d "$ROOT/usr/lib/qemu/block-nfs.so" | grep -q 'libnfs\.so']])
		end
		if sub == "hw-display-virtio-gl" then
			sh.run([[readelf -d "$ROOT/usr/lib/qemu/hw-display-virtio-gpu-gl.so" | grep -qF '[libvirglrenderer.so.1]']])
		end
	end
	return true
end
