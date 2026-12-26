local version = ZOI.VERSION or "13.1.10"
-- Upstream names its release tarballs after the version and the build
-- number of the release.
local build_number = "25901045"
local sha512 =
	"f158f0a767797eaff75db75441231eac91a146687f50280ad55c6a66cb33d75970c1cd1ebbe74f3abc419d25d72d183ec27a96545d57e0be20a31fe789c2bf8f"
-- The release tarball attached to upstream's GitHub release (unsigned).
-- Arch Linux builds the git tag, and Gentoo and Alpine Linux have not
-- packaged this version yet, so the hash was computed from the downloaded
-- file.
local files = REQUIRE("files")
local once = REQUIRE("once")

-- Split as Fedora Linux (Arch Linux ships one package):
--   main:    vmtoolsd and its service plugins (with resolutionKMS, which
--            resizes the screen through the vmwgfx DRM driver), VGAuth,
--            the HGFS and vmblock FUSE file systems, the libraries and
--            their headers
--   desktop: vmware-user (the user session agent, started from XDG
--            autostart through the setuid vmware-user-suid-wrapper), its
--            plugins (desktop events, resolution setting, drag and drop
--            and copy and paste) and vmwgfxctrl
--   docs:    the Doxygen API reference (in Arch Linux's package)
local desktop_files = {
	"etc/xdg/autostart/vmware-user.desktop",
	"usr/bin/vmware-user",
	"usr/bin/vmware-user-suid-wrapper",
	"usr/bin/vmwgfxctrl",
	"usr/lib/open-vm-tools/plugins/vmusr",
}

metadata({
	name = "open-vm-tools",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Open source implementation of VMware Tools, for VMware guests",
	website = "https://github.com/vmware/open-vm-tools",
	git = "https://github.com/vmware/open-vm-tools",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "VMware, Inc. and the open-vm-tools contributors",
		website = "https://github.com/vmware/open-vm-tools",
	},
	sub_packages = { "main", "desktop", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"vmhgfs-fuse",
			"vmtoolsd",
			"vmware-checkvm",
			"vmware-hgfsclient",
			"vmware-namespace-cmd",
			"vmware-rpctool",
			"vmware-toolbox-cmd",
			"vmware-vgauth-cmd",
			"vmware-vmblock-fuse",
			"vmware-xferlogs",
		},
		desktop = { "vmware-user", "vmware-user-suid-wrapper", "vmwgfxctrl" },
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_backup = {
		main = {
			"${usrroot}/etc/pam.d/vmtoolsd",
			"${usrroot}/etc/vmware-tools/vgauth.conf",
		},
		desktop = { "${usrroot}/etc/xdg/autostart/vmware-user.desktop" },
		docs = {},
	},
	tags = { "c", "daemon", "vmware", "virtualization", "guest" },
	sources = {
		{
			url = "https://github.com/vmware/open-vm-tools/releases/download/stable-"
				.. version
				.. "/open-vm-tools-"
				.. version
				.. "-"
				.. build_number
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
					"zoi:@core/bash",
					-- CUnit for upstream's unit tests (configure builds
					-- them when it finds CUnit).
					"zoi:@core/cunit",
					-- the API documentation
					"zoi:@core/doxygen",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gzip",
					"zoi:@core/libdnet",
					"zoi:@core/libdrm",
					"zoi:@core/libmspack",
					"zoi:@core/libtirpc",
					"zoi:@core/libxml2",
					"zoi:@core/linux/api-headers",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/rpcsvc-proto",
					-- libudev, for resolutionKMS and vmwgfxctrl
					"zoi:@core/systemd:libs",
					"zoi:@core/tar",
					"zoi:@core/xmlsec",
					-- the desktop sub-package
					"zoi:@core/xorg/libice:dev",
					"zoi:@core/xorg/libsm:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcomposite:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/gtkmm-4.0:dev",
					"zoi:@main/gnome/libsigc-3.0:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			-- lsb-release is left out (the guest OS is read from
			-- /etc/os-release without it). libxml2, OpenSSL and xmlsec are
			-- for the VGAuth service; libdrm and libudev for resolutionKMS.
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/fuse3",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/iproute2",
					"zoi:@core/libdnet",
					"zoi:@core/libdrm",
					"zoi:@core/libmspack",
					"zoi:@core/libtirpc",
					"zoi:@core/libxml2",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/procps-ng",
					"zoi:@core/systemd:libs",
					"zoi:@core/which",
					"zoi:@core/xmlsec",
				},
				optional = {
					"zoi:@core/open-vm-tools:desktop: vmware-user (resolution, drag and drop, copy and paste)",
				},
			},
			desktop = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libdrm",
					"zoi:@core/open-vm-tools",
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libice",
					"zoi:@core/xorg/libsm",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcomposite",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxinerama",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/xorg/libxrender",
					"zoi:@core/xorg/libxtst",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/gtkmm-4.0",
					"zoi:@main/gnome/libsigc-3.0",
				},
			},
			docs = {},
		},
	},
})

service({
	units = {
		systemd = { "vgauthd.service", "vmtoolsd.service", "vmware-vmblock-fuse.service" },
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, BUILD = build_number },
}
local srcdir = "open-vm-tools-" .. version .. "-" .. build_number

function prepare()
	cmd(
		[[
		cd "open-vm-tools-$VER-$BUILD"
		# 0001: Arch Linux's fix for GCC 16 and C23 (const strchr() results,
		#       GLib's g_free macro). The patch is made against the git tree,
		#       whose open-vm-tools/ directory is the tarball's top level.
		patch -Np2 -i "$PKGLUADIR/patches/0001-fix-build-with-gcc-16.patch"
		# 0002, 0003: Arch Linux's VGAuth fixes for OpenSSL 4.x (const
		#       X509 pointers) and xmlsec 1.3.13 (xmlsec/dl.h).
		patch -Np2 -i "$PKGLUADIR/patches/0002-vgauth-openssl-4.patch"
		patch -Np2 -i "$PKGLUADIR/patches/0003-vgauth-xmlsec-1.3.13.patch"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux (which runs autoreconf on its git checkout;
	-- the release tarball ships its configure): with the X11 desktop parts
	-- (vmware-user and its plugins, multimon), resolutionKMS and vmwgfxctrl
	-- (libdrm and libudev), the VGAuth service (xmlsec, OpenSSL, libxml2
	-- and PAM) and the CUnit unit tests. One difference: Arch Linux builds
	-- the desktop parts with GTK 3 and gtkmm 3, which Zoidberg does not
	-- have (gtkmm 3 needs the glibmm 2.4 series); upstream also supports
	-- GTK 4 and gtkmm 4.0, which Fedora Linux builds, so they are used
	-- (without gtkmm the drag and drop and copy and paste plugin would be
	-- left out). The API documentation is built with Doxygen, as Arch Linux
	-- (without Graphviz diagrams, as Arch). Left out: the containerinfo
	-- plugin (needs gRPC and protobuf, which Zoidberg lacks; Arch's build
	-- has no gRPC either). As Gentoo, libdnet is used for the
	-- guest's network information (Linux builds go without it by default),
	-- and named directly since it ships no pkg-config file. configure has
	-- bashisms, so it runs under bash.
	once.run("built", function()
		cmd(
			[[
			cd "open-vm-tools-$VER-$BUILD"
			export CONFIG_SHELL=/bin/bash
			export CUSTOM_DNET_LIBS="-ldnet"
			bash ./configure \
				--prefix=/usr \
				--sbindir=/usr/bin \
				--sysconfdir=/etc \
				--localstatedir=/var \
				--with-udev-rules-dir=/usr/lib/udev/rules.d \
				--without-kernel-modules \
				--with-x \
				--with-gtk4 \
				--with-gtkmm4 \
				--enable-multimon \
				--enable-resolutionkms \
				--enable-vmwgfxctrl \
				--enable-vgauth \
				--disable-containerinfo \
				--enable-docs \
				--enable-tests \
				--enable-deploypkg \
				--with-dnet \
				--with-fuse=fuse3 \
				--with-pam \
				--with-tirpc \
				--without-icu \
				--disable-static
			make
		]],
			opts
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	cmd(
		[[
		cd "open-vm-tools-$VER-$BUILD"
		make DESTDIR="$ROOT" install
		# Libtool archives are not shipped (as with Arch's !libtool).
		find "$ROOT/usr/lib" -name '*.la' -delete

		# Arch Linux's PAM configuration (through pambase's system-services)
		# and systemd units: open-vm-tools ships none of its own.
		install -Dm644 "$PKGLUADIR/files/vmtoolsd.pam" "$ROOT/etc/pam.d/vmtoolsd"
		install -Dm644 "$PKGLUADIR/files/vmtoolsd.service" \
			"$ROOT/usr/lib/systemd/system/vmtoolsd.service"
		install -Dm644 "$PKGLUADIR/files/vmware-vmblock-fuse.service" \
			"$ROOT/usr/lib/systemd/system/vmware-vmblock-fuse.service"
		# Beyond Arch (which ships none): a unit for the VGAuth service,
		# as Fedora's vgauthd.service, so that enabling vmtoolsd.service
		# can pull it in.
		install -Dm644 "$PKGLUADIR/files/vgauthd.service" \
			"$ROOT/usr/lib/systemd/system/vgauthd.service"
		# vmware-user-suid-wrapper starts vmtoolsd for the user session
		# with the vmblock file system: setuid root, as Arch Linux and
		# Fedora Linux.
		chmod 4755 "$ROOT/usr/bin/vmware-user-suid-wrapper"
	]],
		opts
	)
	local docs_files = { "usr/share/doc/open-vm-tools/api" }
	if sub == "main" then
		files.remove(desktop_files)
		files.remove(docs_files)
	elseif sub == "desktop" then
		files.keep(desktop_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end
	zlicense(srcdir .. "/LICENSE")
	zlicense(srcdir .. "/COPYING")
	zdoc(srcdir .. "/README")
	zdoc(srcdir .. "/NEWS")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's CUnit tests (`make check`, as Arch Linux), then the
		-- staged files. The programs exit at once outside a VMware guest
		-- (even for --version), so only check that they and the plugins
		-- load: every library they need resolves, against the staged ones.
		main = [[
			make -C "open-vm-tools-$VER-$BUILD" check
			test -f "$ROOT/usr/lib/systemd/system/vmtoolsd.service"
			test -f "$ROOT/usr/lib/systemd/system/vgauthd.service"
			test -f "$ROOT/etc/vmware-tools/vgauth.conf"
			test -x "$ROOT/usr/bin/VGAuthService"
			test -f "$ROOT/usr/lib/udev/rules.d/99-vmware-scsi-udev.rules"
			test -f "$ROOT/usr/lib/open-vm-tools/plugins/vmsvc/libdeployPkgPlugin.so"
			test ! -e "$ROOT/usr/bin/vmware-user-suid-wrapper"
			test ! -e "$ROOT/usr/lib/open-vm-tools/plugins/vmusr"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			out="$(ldd "$ROOT/usr/bin/vmtoolsd" "$ROOT/usr/bin/vmware-toolbox-cmd" \
				"$ROOT/usr/bin/VGAuthService" "$ROOT/usr/bin/vmware-vgauth-cmd" \
				"$ROOT"/usr/lib/open-vm-tools/plugins/vmsvc/*.so)"
			if printf '%s\n' "$out" | grep -q 'not found'; then
				printf '%s\n' "$out"
				exit 1
			fi
			# libdnet is linked in (for the guest network information).
			ldd "$ROOT/usr/lib/libvmtools.so" "$ROOT"/usr/lib/open-vm-tools/plugins/vmsvc/*.so | grep -q libdnet
			# VGAuth's SAML verification links xmlsec.
			ldd "$ROOT/usr/bin/VGAuthService" | grep -q libxmlsec1
			# resolutionKMS links libdrm and libudev directly (without them
			# it would look them up at run time).
			ldd "$ROOT/usr/lib/open-vm-tools/plugins/vmsvc/libresolutionKMS.so" | grep -q libudev
		]],
		-- The session agent's files, the setuid wrapper, and the plugins
		-- resolving against the main package's libraries in the build tree.
		desktop = [[
			src="$PWD/open-vm-tools-$VER-$BUILD"
			test "$(readlink "$ROOT/usr/bin/vmware-user")" = vmware-user-suid-wrapper
			test -u "$ROOT/usr/bin/vmware-user-suid-wrapper"
			grep -qx 'Exec=/usr/bin/vmware-user-suid-wrapper' "$ROOT/etc/xdg/autostart/vmware-user.desktop"
			for p in desktopEvents dndcp resolutionSet; do
				test -f "$ROOT/usr/lib/open-vm-tools/plugins/vmusr/lib$p.so"
			done
			export LD_LIBRARY_PATH="$(dirname "$(find "$src" -path '*/.libs/libvmtools.so.0' | head -n1)"):$(dirname "$(find "$src" -path '*/.libs/libhgfs.so.0' | head -n1)")"
			out="$(ldd "$ROOT/usr/bin/vmwgfxctrl" "$ROOT"/usr/lib/open-vm-tools/plugins/vmusr/*.so)"
			if printf '%s\n' "$out" | grep -q 'not found'; then
				printf '%s\n' "$out"
				exit 1
			fi
			ldd "$ROOT/usr/lib/open-vm-tools/plugins/vmusr/libdndcp.so" | grep -q 'libgtkmm-4.0.so'
			ldd "$ROOT/usr/lib/open-vm-tools/plugins/vmusr/libresolutionSet.so" | grep -q libXrandr
		]],
		docs = [[
			test -f "$ROOT/usr/share/doc/open-vm-tools/api/html/index.html"
		]],
	}
	if checks[sub] then
		cmd(checks[sub], opts)
	end
	return true
end
