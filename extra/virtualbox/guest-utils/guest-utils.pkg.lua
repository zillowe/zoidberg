local version = ZOI.VERSION or "7.2.24"
local sh = REQUIRE("sh")
-- Upstream's release tarball (the same as @extra/virtualbox's), pinned by
-- the sha512 in Gentoo's Manifest and the sha256 upstream publishes in its
-- SHA256SUMS file for the release (also Arch Linux's PKGBUILD). Upstream
-- signs nothing.
local sha512 =
	"d37fbbff0444e4a2abe01aa840628ef6b09266548be861599fd22a30df3281f05fef57c05195efc2f159064dfe7499e93df16b47c982fc68a74c07b9bf7f82c2"
local sha256 = "5edaf2571f419052470d2884ec38896867300b6314b2acf752591854c07c82d8"
-- Arch Linux's patches that apply to the additions, and Gentoo's C23 fix
-- that Fedora applies.
local patches = {
	"0001-no-vboxvideo.patch",
	"0002-vbglR3GuestCtrlDetectPeekGetCancelSupport.patch",
	"0003-update-xclient-script.patch",
	"0004-c23-stdbool.patch",
}

-- A source build in the extra tier with prebuilt components (Zoidberg
-- guidelines, 3.4): VirtualBox builds only with kBuild (kmk and its
-- tools), and upstream runs the prebuilt kBuild it ships in the tarball
-- (kBuild/bin/linux.<arch>/: kmk, kmk_sed, kmk_ash and the other kmk_*
-- tools), as Arch Linux builds with it. kBuild itself has had no release
-- since 0.1.5 (it lives in Subversion only), so it cannot be packaged
-- from a release archive; once it can, this package can be built with it
-- and move to main. The build tools are used at build time only: nothing
-- prebuilt is installed. The other prebuilt tools in the tarball (tools/)
-- are deleted, and NASM is the system's (@core/nasm).
--
-- The userspace of the VirtualBox Guest Additions, for Parlex running in
-- a VirtualBox VM: the guest kernel drivers (vboxguest, vboxsf,
-- vboxvideo) are in mainline Linux and @core/linux builds them as
-- modules. Built as Fedora and Alpine Linux build the additions alone
-- (configure --only-additions, kmk VBOX_ONLY_ADDITIONS=1), with the
-- system's zlib, OpenSSL, liblzma, libpng, libxml2, curl, Ogg and Vorbis
-- instead of upstream's copies (as Fedora removes them; the bundled LZF
-- and libtpms stay, as they are not packaged and not linked into the
-- additions), and packaged as Arch Linux's virtualbox-guest-utils (Arch
-- builds the additions as part of all of VirtualBox, which needs Qt,
-- Java and gsoap): VBoxService (time sync, guest properties, shared
-- folder automounting, guest control) with Arch Linux's unit, which only
-- runs in VirtualBox (ConditionVirtualization=oracle), VBoxClient
-- (clipboard, drag and drop, seamless, display resizing through
-- VBoxDRMClient, which works on Wayland) started by XDG autostart,
-- VBoxControl, VBoxAudioTest, pam_vbox (automatic logon), the udev rule
-- for the devices and the vboxsf group for shared folders. Upstream's
-- test cases are not built (as Arch Linux); test() checks the staged
-- programs.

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
	name = "guest-utils",
	repo = "extra/virtualbox",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "VirtualBox Guest userspace utilities",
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
	bins = { "VBoxAudioTest", "VBoxClient", "VBoxClient-all", "VBoxControl", "VBoxDRMClient", "VBoxService" },
	replaces = { "@extra/virtualbox-guest-utils<=7.2.24" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "VBoxService" },
		hints = {
			dnf = "virtualbox-guest-additions",
			pacman = "virtualbox-guest-utils",
			apt = "virtualbox-guest-utils",
		},
	},
	tags = { "c++", "virtualization", "virtualbox", "guest", "daemon" },
	quiet = { "build" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/gcc",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/nasm",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxmu:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/pam",
			"zoi:@core/zlib",
			-- dlopen()ed by VBoxClient, as Arch Linux lists them.
			"zoi:@core/dbus",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxfixes",
			"zoi:@core/xorg/libxmu",
			"zoi:@core/xorg/libxt",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/xorg/xrandr",
		},
	},
})

service({
	units = {
		systemd = { "vboxservice.service" },
	},
})

local src = "VirtualBox-" .. version
-- kmk's settings, as Fedora passes them for the additions alone: NASM,
-- and the system's libraries in place of the removed copies.
local kmk_args = [[
	VBOX_ONLY_ADDITIONS=1 \
	KBUILD_VERBOSE=2 \
	DONT_USE_YASM=1 \
	TOOL_NASM_AS=nasm \
	VBOX_USE_SYSTEM_XORG_HEADERS=1 \
	VBOX_USE_SYSTEM_GL_HEADERS=1 \
	VBOX_NO_LEGACY_XORG_X11=1 \
	SDK_VBoxLibPng_INCS=/usr/include/libpng16 \
	SDK_VBoxLibXml2_INCS=/usr/include/libxml2 \
	SDK_VBoxOpenSslStatic_INCS=/usr/include/openssl \
	SDK_VBoxOpenSslStatic_LIBS="ssl crypto" \
	SDK_VBoxLibLzma_INCS="" \
	SDK_VBoxZlib_INCS="" \
	VBOX_BUILD_PUBLISHER=_Zoi
]]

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
		# As Fedora: no prebuilt Python bytecode, other systems' additions,
		# prebuilt tools (tools/; the kBuild binaries stay, see the top),
		# bundled X headers and Mesa, or copies of libraries the system has.
		find . -name '*.py[co]' -delete
		rm -r src/VBox/Additions/win src/VBox/Additions/os2 tools
		rm -r src/VBox/Additions/x11/x11include src/VBox/Additions/3D/mesa/mesa-*/
		rm -r src/VBox/Runtime/r3/darwin src/VBox/Runtime/r0drv/darwin src/VBox/Runtime/darwin
		rm -r src/libs/curl-8.*/ src/libs/liblzma-5.*/ src/libs/libogg-1.*/ src/libs/libpng-1.*/ \
			src/libs/libvorbis-1.*/ src/libs/libxml2-2.*/ src/libs/openssl-3.*/ src/libs/zlib-1.*/
		case "$(uname -m)" in
			x86_64) kbuild_arch=amd64 ;;
			aarch64) kbuild_arch=arm64 ;;
			*) kbuild_arch="$(uname -m)" ;;
		esac
		test -x "kBuild/bin/linux.$kbuild_arch/kmk"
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
		# As Arch Linux, makeself (for upstream's .run installer) is not
		# needed.
		./configure --only-additions --disable-kmods --with-makeself=/usr/bin/echo
		. ./env.sh
		umask 0022
		kmk -j"$(nproc)" ]] .. kmk_args .. [[

		touch ../.zoi-built
	]],
		{ SRC = src }
	)
end

function package()
	-- Arch Linux's virtualbox-guest-utils.
	sh.run(
		[[
		cd "$SRC"
		bin="$(echo out/linux.*/release/bin/additions)"
		test -d "$bin"
		install -d "$ROOT/usr/bin"
		install -m0755 "$bin/VBoxAudioTest" "$bin/VBoxClient" "$bin/VBoxControl" \
			"$bin/VBoxDRMClient" "$bin/VBoxService" "$ROOT/usr/bin"
		install -m0755 -D src/VBox/Additions/x11/Installer/98vboxadd-xclient \
			"$ROOT/usr/bin/VBoxClient-all"
		install -m0644 -D src/VBox/Additions/x11/Installer/vboxclient.desktop \
			"$ROOT/etc/xdg/autostart/vboxclient.desktop"
		install -m0755 -D "$bin/pam_vbox.so" "$ROOT/usr/lib/security/pam_vbox.so"
		install -Dm644 "$PKGLUADIR/files/60-vboxguest.rules" "$ROOT/usr/lib/udev/rules.d/60-vboxguest.rules"
		install -Dm644 "$PKGLUADIR/files/vboxservice.service" "$ROOT/usr/lib/systemd/system/vboxservice.service"
		install -Dm644 "$PKGLUADIR/files/virtualbox-guest-utils.sysusers" \
			"$ROOT/usr/lib/sysusers.d/virtualbox-guest-utils.conf"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.CDDL")
end

function test()
	-- The staged programs report the release, and the files that start
	-- them.
	sh.run(
		[[
		"$ROOT/usr/bin/VBoxControl" --version | grep -qF "$VER"
		"$ROOT/usr/bin/VBoxService" --version | grep -qF "$VER"
		test -x "$ROOT/usr/bin/VBoxClient"
		test -x "$ROOT/usr/bin/VBoxDRMClient"
		test -f "$ROOT/usr/lib/security/pam_vbox.so"
		grep -q '^ConditionVirtualization=oracle' "$ROOT/usr/lib/systemd/system/vboxservice.service"
		grep -q '^g vboxsf' "$ROOT/usr/lib/sysusers.d/virtualbox-guest-utils.conf"
		grep -q 'VBoxClient-all' "$ROOT/etc/xdg/autostart/vboxclient.desktop"
	]],
		{ VER = version }
	)
	return true
end
