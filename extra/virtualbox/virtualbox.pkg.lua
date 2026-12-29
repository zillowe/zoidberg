-- Version: always the same as vbox_version in @core/linux, which builds the
-- host kernel modules (linux:virtualbox-host) from this release's tarball:
-- update both together (and @extra/virtualbox/guest-utils, built from the
-- same tarball).
local version = ZOI.VERSION or "7.2.24"
local sh = REQUIRE("sh")
-- Upstream's release tarball, pinned by the sha512 in Gentoo's Manifest
-- and the sha256 upstream publishes in its SHA256SUMS file for the release
-- (also Arch Linux's PKGBUILD). Upstream signs nothing.
local sha512 =
	"d37fbbff0444e4a2abe01aa840628ef6b09266548be861599fd22a30df3281f05fef57c05195efc2f159064dfe7499e93df16b47c982fc68a74c07b9bf7f82c2"
local sha256 = "5edaf2571f419052470d2884ec38896867300b6314b2acf752591854c07c82d8"
-- Arch Linux's patches that apply to the host build (its Guest Additions
-- and DKMS patches are not needed: the additions are not built, the
-- modules are built in @core/linux), and Gentoo's C23 fix.
local patches = {
	"0001-disable-update.patch",
	"0002-drop-Wno-format.patch",
	"0003-properly-handle-i3wm.patch",
	"0004-python-3-12.patch",
	"0005-qt6-6.12-support.patch",
	"0006-c23-stdbool.patch",
}

-- A source build in the extra tier with prebuilt components (Zoidberg
-- guidelines, 3.4), as @extra/virtualbox/guest-utils:
-- - kBuild: VirtualBox builds only with kBuild (kmk and its kmk_* tools),
--   and upstream runs the prebuilt kBuild it ships in the tarball
--   (kBuild/bin/linux.<arch>/), as Arch Linux builds with it. kBuild has
--   had no release since 0.1.5 (it lives in Subversion only), so it cannot
--   be packaged from a release archive. Used at build time only; the other
--   prebuilt tools in the tarball (tools/<platform>/) are deleted, and NASM
--   is the system's (@core/nasm).
-- - The guest firmware images (VBoxEFI-*.fd, from src/VBox/Devices/EFI/
--   FirmwareBin): upstream builds them from the EDK2 sources in the
--   tarball with its own toolchain and ships them prebuilt; the build
--   installs them as they are, as Arch Linux does.
-- - The guest PC and VGA BIOS: without Open Watcom (not packaged), they
--   are assembled from the pre-generated assembly upstream ships for that
--   case (VBoxBiosAlternative*.asm, VBoxVgaBiosAlternative*.asm).
-- Everything else is built from source, against the system's libraries:
-- the bundled copies of curl, libjpeg-turbo, liblzf, liblzma, libogg,
-- libpng, libtpms, libvorbis, libvpx, libxml2, OpenSSL and zlib are deleted
-- (as Fedora deletes them), so configure's choice of the system's copies
-- cannot silently fall back to them. VirtualBox's own forks (DXVK, slirp,
-- lwIP, XPCOM, SoftFloat, libssh) stay.
--
-- The VirtualBox host, as Arch Linux builds it (./configure --disable-docs
-- --disable-kmods --disable-vmmraw --enable-vde --enable-vnc, with its
-- LocalConfig.kmk: FHS paths, hardening, no update check, the GUI as a
-- shared library, VBoxSDL, vbox-img and vboximg-mount), split as Arch
-- Linux splits it (its package names in brackets):
--   main:    the Qt 6 GUI (VirtualBox, VirtualBoxVM), VBoxManage,
--            VBoxHeadless, VBoxSDL (SDL 2, through configure's sdl2-config
--            as Gentoo does), VBoxSVC, the NAT/DHCP/host-only network
--            helpers, VBoxAutostart, VBoxBalloonCtrl, VBoxBugReport,
--            VBoxDTrace, vbox-img and vboximg-mount, the firmware,
--            translations, MIME types and icons, the unattended install
--            templates, the vboxusers group, the udev rules for
--            /dev/vboxdrv* and USB pass-through, modules-load.d for the
--            host modules (Arch Linux ships it in virtualbox-host-dkms; it
--            is here so that it does not depend on which kernel provides
--            them) and vboxreload [virtualbox]
--   sdk:     the SDK (XPCOM bindings, IDL) and the Python bindings
--            (vboxapi, vboxshell.py) [virtualbox-sdk]
--   ext-vnc: the VNC server extension pack (GPL, libvncserver)
--            [virtualbox-ext-vnc]
-- Arch Linux's virtualbox-host-dkms is @core/linux's virtualbox-host
-- sub-package (the modules built and signed with the kernel); its
-- virtualbox-guest-utils is @extra/virtualbox/guest-utils.
--
-- Left out: the web service (vboxwebsrv, webtest, vboxweb.service) and
-- the Java bindings, which need gSOAP and a JDK 8 (wsimport), neither
-- packaged; the user manual (--disable-docs, as Arch Linux: DITA-OT and
-- TeX Live); the Guest Additions (VBOX_WITHOUT_ADDITIONS, as Gentoo: they
-- are @extra/virtualbox/guest-utils). Oracle's non-free Extension Pack is
-- @extra/virtualbox/ext-oracle (built locally).
--
-- The programs that open /dev/vboxdrv (VirtualBoxVM, VBoxHeadless,
-- VBoxSDL, VBoxNetAdpCtl, VBoxNetDHCP, VBoxNetNAT, VBoxVolInfo) are
-- hardened set-user-ID root programs, as upstream and Arch Linux install
-- them: package() sets the bits, which Zoi keeps on system installs, and
-- the install hooks below set them again (owner root) in case an older
-- Zoi or the file system dropped them.
--
-- Upstream's test cases are not built (as Arch Linux); test() checks the
-- staged programs, their set-user-ID bits and paths, and the bindings.

local setuid_programs = "VirtualBoxVM VBoxSDL VBoxHeadless VBoxNetAdpCtl VBoxNetDHCP VBoxNetNAT VBoxVolInfo"
local setuid_hook = [[
	for f in ]] .. setuid_programs .. [[; do
		p="/usr/lib/virtualbox/$f"
		[ -e "$p" ] || continue
		chown root:root "$p"
		chmod 4755 "$p"
	done
]]
local notice = [[
	if [ -e /usr/lib/virtualbox/VBoxSVC ]; then
		echo "VirtualBox: VMs need the host kernel modules: zoi install @core/linux:virtualbox-host"
		echo "VirtualBox: add users who pass USB devices to VMs to the vboxusers group"
	fi
]]
hooks({
	post_install = { setuid_hook, notice },
	post_upgrade = { setuid_hook },
})

local sources = {
	{
		url = "https://download.virtualbox.org/virtualbox/" .. version .. "/VirtualBox-" .. version .. ".tar.bz2",
		sha512 = sha512,
		sha256 = sha256,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "virtualbox",
	repo = "extra",
	version = version,
	revision = "2",
	-- Without link-time optimisation: it renames symbols, which the build's own
	-- check of the runtime's symbols (mangling.h) refuses.
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Powerful x86 virtualization for enterprise as well as home use",
	long_description = [[
VirtualBox runs other operating systems in virtual machines, each in a window on this computer.

- Snapshots keep the state of a machine, to go back to it later
- Virtual networks connect machines with each other and with the outside
- USB devices of this computer can be used in a machine
- Machines can be exported, and imported on another computer

Shared folders and a screen that fits the window need the Guest Additions installed in the machine.
]],
	screenshots = {
		{ url = "https://www.virtualbox.org/raw-attachment/wiki/Screenshots/OpenSuse13.2_on_Windows_7.png", caption = "The manager and a running machine" },
	},
	categories = { "system" },
	website = "https://www.virtualbox.org/",
	git = "https://github.com/VirtualBox/virtualbox",
	license = "GPL-3.0-only AND (GPL-3.0-only OR CDDL-1.0)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Oracle and the VirtualBox contributors",
		website = "https://www.virtualbox.org/",
	},
	sub_packages = { "main", "sdk", "ext-vnc" },
	main_subs = { "main" },
	bins = {
		"VBox",
		"VirtualBox",
		"VirtualBoxVM",
		"VBoxManage",
		"VBoxSDL",
		"VBoxHeadless",
		"VBoxBugReport",
		"VBoxBalloonCtrl",
		"VBoxAutostart",
		"VBoxDTrace",
		"virtualbox",
		"virtualboxvm",
		"vboxmanage",
		"vboxsdl",
		"vboxheadless",
		"vboxbugreport",
		"vboxballoonctrl",
		"vboxautostart",
		"vboxdtrace",
		"vbox-img",
		"vboximg-mount",
		"vboxreload",
		"rcvboxdrv",
	},
	sub_bins = {
		sdk = {},
		["ext-vnc"] = {},
	},
	backup = { "${usrroot}/etc/vbox/vbox.cfg" },
	sub_backup = {
		main = { "${usrroot}/etc/vbox/vbox.cfg" },
		sdk = {},
		["ext-vnc"] = {},
	},
	-- Upstream installs these set-user-ID root (see the top). The ring-0
	-- images (VMMR0.r0, VBoxDDR0.r0), which VirtualBox loads into the
	-- kernel through vboxdrv, have text relocations and an executable
	-- stack, and so does the iPXE boot ROM image; Gentoo lists the same
	-- files in its QA exceptions.
	lint_ignore = { "perm-setuid", "elf-textrel", "elf-execstack" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "3h",
	},
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "VBoxManage" },
		hints = { dnf = "VirtualBox", pacman = "virtualbox", apt = "virtualbox" },
	},
	tags = { "c++", "qt", "virtualization", "virtualbox", "emulator", "hypervisor" },
	quiet = { "build" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				-- Arch Linux's makedepends, mapped; not needed here: cdrkit,
				-- libidl2, xorg-server-devel and linux-headers (Guest
				-- Additions and kernel modules), git, gsoap and jdk8-openjdk
				-- (not packaged, see the top) and sdl_ttf (VBoxSDL's secure
				-- label is not part of the open-source build).
				required = {
					"zoi:@core/acpica",
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/curl",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/glslang",
					"zoi:@core/libcap",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libogg:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtpms:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/libvpx:dev",
					"zoi:@core/libxcrypt",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/make",
					"zoi:@core/nasm",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/sdl2-compat:dev",
					"zoi:@core/vde2",
					"zoi:@core/which",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxcomposite:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxmu:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/glu",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/scxml:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/liblzf:dev",
					"zoi:@main/libvncserver:dev",
					"zoi:@main/mesa",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			-- Arch Linux's depends, mapped.
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libcap",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libogg",
					"zoi:@core/libpng",
					"zoi:@core/libtpms",
					"zoi:@core/libvorbis",
					"zoi:@core/libvpx",
					"zoi:@core/libxml2",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/openssl",
					"zoi:@core/procps-ng",
					"zoi:@core/python",
					"zoi:@core/sdl2-compat",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xorg/libxinerama",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/xorg/libxt",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/scxml",
					"zoi:@main/kde/qt6/tools",
					"zoi:@main/libglvnd",
					"zoi:@main/liblzf",
					"zoi:@main/shared-mime-info",
				},
				optional = {
					-- Optional, not required: VirtualBox needs a kernel's
					-- modules to run VMs, but which kernel provides them is
					-- the system's choice (another kernel package, or the
					-- host's own on other systems); VBoxManage, vbox-img
					-- and the SDK work without them. Same version as this
					-- package (see the top).
					"zoi:@core/linux:virtualbox-host: the host kernel modules for @core/linux (vboxdrv, vboxnetflt, vboxnetadp)",
					-- dlopen()ed.
					"zoi:@core/alsa/lib: ALSA audio",
					"zoi:@core/pulseaudio:libs: PulseAudio (and PipeWire) audio",
					"zoi:@core/dbus: host power and network notifications",
					"zoi:@core/vde2: Virtual Distributed Ethernet networking",
					"zoi:@main/kde/qt6/wayland: the GUI on Wayland without XWayland",
					"zoi:@extra/virtualbox/ext-oracle: Oracle's non-free Extension Pack (USB 2.0/3.0, VRDP, disk encryption)",
					"zoi:@extra/virtualbox:ext-vnc: VNC server for VM displays",
					"zoi:@extra/virtualbox:sdk: the SDK and Python bindings",
				},
			},
			sdk = {
				required = {
					"zoi:@core/python",
					"zoi:@extra/virtualbox",
				},
			},
			["ext-vnc"] = {
				required = {
					"zoi:@extra/virtualbox",
					"zoi:@main/libvncserver",
				},
			},
		},
	},
})

local src = "VirtualBox-" .. version

function prepare()
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-prepared") then
		return
	end
	for _, p in ipairs(patches) do
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
	end
	sh.run(
		[[
		cd "$SRC"
		# No prebuilt Python bytecode; no prebuilt tools for any platform
		# (tools/<platform>/; the kBuild binaries stay, see the top, and so
		# do the kBuild unit and tool definitions); no bundled copies of
		# libraries the system has (configure picks the system's).
		find . -name '*.py[co]' -delete
		find tools -mindepth 1 -maxdepth 1 ! -name kBuildTools ! -name kBuildUnits \
			-exec rm -r {} +
		rm -r src/libs/curl-*/ src/libs/libjpeg-turbo-*/ src/libs/liblzf-*/ \
			src/libs/liblzma-*/ src/libs/libogg-*/ src/libs/libpng-*/ \
			src/libs/libtpms-*/ src/libs/libvorbis-*/ src/libs/libvpx-*/ \
			src/libs/libxml2-*/ src/libs/openssl-*/ src/libs/zlib-*/
		case "$(uname -m)" in
			x86_64) kbuild_arch=amd64 ;;
			aarch64) kbuild_arch=arm64 ;;
			*) kbuild_arch="$(uname -m)" ;;
		esac
		test -x "kBuild/bin/linux.$kbuild_arch/kmk"
		# VBoxSDL is built with SDL 2 (sdl2-compat), which configure only
		# finds through sdl2-config, as Gentoo does.
		sed -i 's/sdl-config/sdl2-config/' configure
		cp "$PKGLUADIR/files/LocalConfig.kmk" .
		echo "VBOX_GCC_OPT=${CXXFLAGS:-}" >> LocalConfig.kmk
		touch ../.zoi-prepared
	]],
		{ SRC = src }
	)
end

function build()
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	sh.run(
		[[
		cd "$SRC"
		# As Arch Linux; makeself (for upstream's .run installer) is not
		# needed. No gSOAP: the web service is not built; no JDK: no Java
		# bindings.
		./configure \
			--disable-docs \
			--disable-java \
			--disable-kmods \
			--disable-vmmraw \
			--enable-vde \
			--enable-vnc \
			--with-makeself=/usr/bin/echo
		grep -q '^VBOX_WITH_PYTHON *:\?= *1' AutoConfig.kmk
		. ./env.sh
		umask 0022
		kmk -j"$(nproc)" KBUILD_VERBOSE=2 VBOX_BUILD_PUBLISHER=_Zoi
		# The VNC extension pack.
		kmk -C src/VBox/ExtPacks/VNC KBUILD_VERBOSE=2 VBOX_BUILD_PUBLISHER=_Zoi packing
		touch ../.zoi-built
	]],
		{ SRC = src }
	)
end

-- Arch Linux's package_virtualbox (without the web service).
local package_main = [[
	cd "$SRC"
	. ./env.sh
	cd "out/linux.$BUILD_PLATFORM_ARCH/release/bin"
	L="$ROOT/usr/lib/virtualbox"
	S="$ROOT/usr/share/virtualbox"

	# Libraries, ring-0 images, firmware and programs outside PATH.
	install -d -m0755 "$L"
	install -m0755 ./*.so -t "$L"
	install -m0644 ./*.r0 VBoxEFI*.fd -t "$L"
	# Hardened programs: set-user-ID root.
	install -m4755 ]] .. setuid_programs .. [[ -t "$L"
	install -m0755 VirtualBox VBoxManage VBoxSVC VBoxExtPackHelperApp \
		VBoxAutostart VBoxBalloonCtrl VBoxBugReport VBoxAudioTest VBoxDTrace \
		vbox-img vboximg-mount -t "$L"
	install -d -m0755 "$L/components" "$L/ExtensionPacks"
	install -m0755 components/* -t "$L/components"

	# The launcher script and its names in PATH.
	install -Dm0755 VBox.sh "$ROOT/usr/bin/VBox"
	for i in VirtualBox VirtualBoxVM VBoxManage VBoxSDL VBoxHeadless VBoxBugReport \
		VBoxBalloonCtrl VBoxAutostart VBoxDTrace; do
		ln -sf VBox "$ROOT/usr/bin/$i"
		ln -sf VBox "$ROOT/usr/bin/$(echo "$i" | tr '[:upper:]' '[:lower:]')"
	done
	for i in vbox-img vboximg-mount; do
		ln -s "../lib/virtualbox/$i" "$ROOT/usr/bin/$i"
	done

	# VBoxDTrace's D libraries.
	install -d -m0755 "$S/dtrace/lib/$BUILD_PLATFORM_ARCH"
	install -m0644 "dtrace/lib/$BUILD_PLATFORM_ARCH"/*.d -t "$S/dtrace/lib/$BUILD_PLATFORM_ARCH"

	# Translations, the USB node script (udev rules) and VBoxSysInfo.sh,
	# the unattended install templates.
	install -d -m0755 "$S/nls"
	install -m0644 nls/*.qm -t "$S/nls"
	install -m0755 VBoxCreateUSBNode.sh VBoxSysInfo.sh -t "$S"
	cp -r UnattendedTemplates "$S/"

	# Icons, the desktop file and the MIME types.
	install -Dm0644 VBox.png "$ROOT/usr/share/pixmaps/VBox.png"
	for d in icons/*; do
		install -d "$ROOT/usr/share/icons/hicolor/${d#icons/}/mimetypes"
		install -m0644 "$d"/* -t "$ROOT/usr/share/icons/hicolor/${d#icons/}/mimetypes"
	done
	install -Dm0644 virtualbox.desktop "$ROOT/usr/share/applications/virtualbox.desktop"
	install -Dm0644 virtualbox.xml "$ROOT/usr/share/mime/packages/virtualbox.xml"

	# Where VBox.sh finds the installation.
	echo 'INSTALL_DIR=/usr/lib/virtualbox' | install -Dm0644 /dev/stdin "$ROOT/etc/vbox/vbox.cfg"

	# The vboxusers group, the device and USB udev rules, loading the
	# host modules at boot, and the module reloading shortcut.
	install -Dm0644 "$PKGLUADIR/files/60-vboxdrv.rules" "$ROOT/usr/lib/udev/rules.d/60-vboxdrv.rules"
	install -Dm0644 "$PKGLUADIR/files/virtualbox.sysusers" "$ROOT/usr/lib/sysusers.d/virtualbox.conf"
	install -Dm0644 "$PKGLUADIR/files/virtualbox.modules-load" "$ROOT/usr/lib/modules-load.d/virtualbox.conf"
	install -Dm0755 "$PKGLUADIR/files/vboxreload" "$ROOT/usr/bin/vboxreload"
	ln -s vboxreload "$ROOT/usr/bin/rcvboxdrv"
]]

-- Arch Linux's package_virtualbox-sdk.
local package_sdk = [[
	cd "$SRC"
	. ./env.sh
	cd "out/linux.$BUILD_PLATFORM_ARCH/release/bin"
	L="$ROOT/usr/lib/virtualbox"
	install -Dm0755 vboxshell.py "$L/vboxshell.py"
	(
		cd sdk/installer/python
		VBOX_INSTALL_PATH=/usr/lib/virtualbox python vboxapisetup.py install --root "$ROOT"
	)
	cp -r sdk "$L/"
	rm -r "$L/sdk/installer"
]]

-- Arch Linux's package_virtualbox-ext-vnc.
local package_vnc = [[
	cd "$SRC"
	. ./env.sh
	D="$ROOT/usr/lib/virtualbox/ExtensionPacks/VNC"
	install -d "$D"
	tar --no-same-owner -xzf "out/linux.$BUILD_PLATFORM_ARCH/release/packages"/VNC-*.vbox-extpack -C "$D"
]]

function package(args)
	local sub = (args and args.sub) or "main"
	local scripts = { main = package_main, sdk = package_sdk, ["ext-vnc"] = package_vnc }
	if scripts[sub] then
		sh.run(scripts[sub], { SRC = src })
	end
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.CDDL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged programs report the release; the hardened ones are
		-- set-user-ID root programs in the configured place, linked to the
		-- private libraries there; the GUI, firmware, group, rules and
		-- modules-load file are in place.
		main = [[
			L="$ROOT/usr/lib/virtualbox"
			LD_LIBRARY_PATH="$L" "$L/VBoxManage" --version | grep -qF "$VER"
			test -x "$L/vbox-img"
			test -x "$L/vboximg-mount"
			for f in $SETUID; do
				test -u "$L/$f" || { echo "$f is not set-user-ID" >&2; exit 1; }
			done
			readelf -d "$L/VBoxSVC" | grep -q 'R.*PATH.*/usr/lib/virtualbox'
			test -f "$L/VirtualBoxVM.so"
			test -f "$L/UICommon.so"
			test -f "$L/VBoxPython3.so"
			test -f "$L/VMMR0.r0"
			test -f "$L/VBoxEFI-amd64.fd" || test -f "$L/VBoxEFI-arm64.fd"
			test -f "$L/components/VBoxXPCOMBase.xpt"
			test -f "$L/components/VBoxC.so"
			test -L "$ROOT/usr/bin/VirtualBox"
			test -L "$ROOT/usr/bin/vboxmanage"
			test -x "$ROOT/usr/bin/VBox"
			grep -qx 'INSTALL_DIR=/usr/lib/virtualbox' "$ROOT/etc/vbox/vbox.cfg"
			grep -q '^g vboxusers' "$ROOT/usr/lib/sysusers.d/virtualbox.conf"
			grep -q 'vboxdrvu' "$ROOT/usr/lib/udev/rules.d/60-vboxdrv.rules"
			grep -qx vboxdrv "$ROOT/usr/lib/modules-load.d/virtualbox.conf"
			test -x "$ROOT/usr/share/virtualbox/VBoxCreateUSBNode.sh"
			test -f "$ROOT/usr/share/applications/virtualbox.desktop"
			ls "$ROOT/usr/share/virtualbox/nls"/*.qm > /dev/null
		]],
		-- The Python bindings are installed for the system's Python and
		-- compile, and the SDK has its XPCOM headers, IDL and Python glue.
		sdk = [[
			site="$(python -c 'import sysconfig; print(sysconfig.get_path("purelib"))')"
			test -f "$ROOT$site/vboxapi/__init__.py"
			test -f "$ROOT$site/vboxapi/VirtualBox_constants.py"
			python -I -c 'import ast, sys; [ast.parse(open(f).read(), f) for f in sys.argv[1:] ]' \
				"$ROOT$site/vboxapi/__init__.py" "$ROOT$site/vboxapi/VirtualBox_constants.py"
			test -f "$ROOT/usr/lib/virtualbox/vboxshell.py"
			test -d "$ROOT/usr/lib/virtualbox/sdk/bindings/xpcom/python"
			test -d "$ROOT/usr/lib/virtualbox/sdk/bindings/xpcom/include"
			ls "$ROOT/usr/lib/virtualbox/sdk/bindings/xpcom/idl"/*.idl > /dev/null
		]],
		-- The extension pack's description and its module for this
		-- platform.
		["ext-vnc"] = [[
			D="$ROOT/usr/lib/virtualbox/ExtensionPacks/VNC"
			grep -q '<Name>VNC</Name>' "$D/ExtPack.xml"
			test -n "$(find "$D" -name 'VBoxVNC*.so' | head -1)"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version, SETUID = setuid_programs })
	end
	return true
end
