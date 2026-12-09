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

metadata({
	name = "open-vm-tools",
	repo = "core",
	version = version,
	revision = "1",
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
	bins = {
		"vmhgfs-fuse",
		"vmtoolsd",
		"vmware-checkvm",
		"vmware-hgfsclient",
		"vmware-namespace-cmd",
		"vmware-rpctool",
		"vmware-toolbox-cmd",
		"vmware-vmblock-fuse",
		"vmware-xferlogs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	backup = {
		"${usrroot}/etc/pam.d/vmtoolsd",
	},
	tags = { "c", "daemon", "vmware", "virtualization", "guest" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/curl",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gzip",
					"zoi:@core/libdnet",
					"zoi:@core/libmspack",
					"zoi:@core/libtirpc",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/rpcsvc-proto",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		-- Arch Linux's X11/GTK libraries are left out (built without X), as
		-- are xmlsec and uriparser (no VGAuth service), and lsb-release
		-- (the guest OS is read from /etc/os-release without it).
		required = {
			"zoi:@core/bash",
			"zoi:@core/fuse3",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/iproute2",
			"zoi:@core/libdnet",
			"zoi:@core/libmspack",
			"zoi:@core/libtirpc",
			"zoi:@core/pam",
			"zoi:@core/procps-ng",
			"zoi:@core/which",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, BUILD = build_number, SHA512 = sha512 },
}
local srcdir = "open-vm-tools-" .. version .. "-" .. build_number

function prepare()
	cmd(
		[[
		tarball="open-vm-tools-$VER-$BUILD.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/vmware/open-vm-tools/releases/download/stable-$VER/$tarball" \
			-o "$tarball"
		echo "$SHA512  $tarball" | sha512sum -c -
		tar -xf "$tarball"
		cd "open-vm-tools-$VER-$BUILD"
		# 0001: Arch Linux's fix for GCC 16 and C23 (const strchr() results,
		#       GLib's g_free macro). The patch is made against the git tree,
		#       whose open-vm-tools/ directory is the tarball's top level.
		patch -Np2 -i "$PKGLUADIR/patches/0001-fix-build-with-gcc-16.patch"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux (which runs autoreconf on its git checkout;
	-- the release tarball ships its configure), for a guest without a
	-- desktop: no X11/GTK parts (Arch builds them; without X configure
	-- leaves GTK and gtkmm out on its own), and so no multimon,
	-- resolutionKMS or vmwgfxctrl (which also need libdrm). Also left out:
	-- the VGAuth service (needs xmlsec, which Zoidberg does not have), the
	-- containerinfo plugin (needs gRPC and protobuf), the API documentation
	-- and the unit tests (need CUnit, which Zoidberg does not have). As
	-- Gentoo, libdnet is used for the guest's network information (Linux
	-- builds go without it by default), and named directly since it ships
	-- no pkg-config file. configure has bashisms, so it runs under bash.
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
			--without-x \
			--disable-multimon \
			--disable-resolutionkms \
			--disable-vmwgfxctrl \
			--disable-vgauth \
			--without-xmlsec1 \
			--disable-containerinfo \
			--disable-docs \
			--disable-tests \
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
end

function package()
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
	]],
		opts
	)
	zlicense(srcdir .. "/LICENSE")
	zlicense(srcdir .. "/COPYING")
	zdoc(srcdir .. "/README")
	zdoc(srcdir .. "/NEWS")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/lib/systemd/system/vmtoolsd.service"
		test -f "$ROOT/usr/lib/udev/rules.d/99-vmware-scsi-udev.rules"
		test -f "$ROOT/usr/lib/open-vm-tools/plugins/vmsvc/libdeployPkgPlugin.so"
		# The programs exit at once outside a VMware guest (even for
		# --version), so only check that they and the plugins load: every
		# library they need resolves, against the staged ones.
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		out="$(ldd "$ROOT/usr/bin/vmtoolsd" "$ROOT/usr/bin/vmware-toolbox-cmd" \
			"$ROOT"/usr/lib/open-vm-tools/plugins/vmsvc/*.so)"
		if printf '%s\n' "$out" | grep -q 'not found'; then
			printf '%s\n' "$out"
			exit 1
		fi
		# libdnet is linked in (for the guest network information).
		ldd "$ROOT/usr/lib/libvmtools.so" "$ROOT"/usr/lib/open-vm-tools/plugins/vmsvc/*.so | grep -q libdnet
	]],
		opts
	)
	return true
end
