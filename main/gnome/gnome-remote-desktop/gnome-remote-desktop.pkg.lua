local version = ZOI.VERSION or "51.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). Arch Linux checks the git tag's signature; the tarball itself
-- is not signed.
local sha512 = "503e7fce5181915a9aaede8161906b70b4eda374442488ab2ee8ec8136008b3a6547898a62b1c2d536ba324bf04feb1786db06be55c47c164c95332a7136ace1"
local major = version:match("^(%d+)")

-- GNOME's remote desktop server, as Arch Linux builds it: screen sharing
-- and remote login (the system daemon with GDM handover and headless
-- sessions) over RDP (FreeRDP 3, with graphics through Vulkan shaders and
-- VA-API/CUDA hardware encoding, NVENC headers through ffnvcodec, clipboard,
-- audio playback and input, camera and smartcard redirection, file transfer
-- through FUSE, credentials sealed with the TPM through tpm2-tss) and VNC
-- (LibVNCServer, -Dvnc=true as Arch), input through libei, screen capture
-- through PipeWire and mutter's remote desktop interface, polkit rules, the
-- grdctl tool and its manual page (asciidoc), with Arch Linux's patch
-- locking the gnome-remote-desktop system user (patches/0001).
-- Deviation from Arch: no AAC audio. FDK AAC (Arch's libfdk-aac) is not
-- free software and not packaged, and upstream requires it with RDP, so
-- patches/0002 drops it and stops offering AAC to clients: RDP audio is
-- sent as Opus (or PCM). Upstream's tests need a running GNOME session
-- (-Dtests=false, as Arch); test() checks the staged files.

metadata({
	name = "gnome-remote-desktop",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GNOME Remote Desktop server",
	website = "https://gitlab.gnome.org/GNOME/gnome-remote-desktop",
	git = "https://gitlab.gnome.org/GNOME/gnome-remote-desktop",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jonas Ådahl, Pascal Nowack and the GNOME Remote Desktop contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-remote-desktop",
	},
	bins = { "grdctl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "grdctl" },
		hints = {
			dnf = "gnome-remote-desktop",
			pacman = "gnome-remote-desktop",
			apt = "gnome-remote-desktop",
		},
	},
	tags = { "c", "gnome", "remote-desktop", "rdp", "vnc" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-remote-desktop/"
					.. major
					.. "/gnome-remote-desktop-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-remote-desktop/"
					.. major
					.. "/gnome-remote-desktop-"
					.. version
					.. ".tar.xz",
			},
			sha512 = sha512,
		},
		{ path = "patches/0001-Lock-user-account.patch" },
		{ path = "patches/0002-build-without-fdk-aac.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/ffnvcodec-headers",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/krb5",
					"zoi:@core/libdrm",
					"zoi:@core/libsecret",
					"zoi:@core/libva",
					"zoi:@core/libxkbcommon",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/opus:dev",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					-- glslc and spirv-opt, the Vulkan shaders.
					"zoi:@core/shaderc",
					"zoi:@core/spirv-tools",
					"zoi:@core/systemd",
					"zoi:@core/tpm2-tss",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@main/cairo:dev",
					"zoi:@main/freerdp:dev",
					"zoi:@main/libei",
					"zoi:@main/libepoxy",
					"zoi:@main/libnotify:dev",
					"zoi:@main/libvncserver:dev",
					"zoi:@main/pipewire:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fuse3",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/krb5",
			"zoi:@core/libdrm",
			"zoi:@core/libsecret",
			"zoi:@core/libva",
			"zoi:@core/libxkbcommon",
			"zoi:@core/opus",
			"zoi:@core/polkit",
			"zoi:@core/systemd",
			"zoi:@core/systemd:libs",
			"zoi:@core/tpm2-tss",
			"zoi:@core/vulkan-icd-loader",
			"zoi:@main/cairo",
			"zoi:@main/dconf",
			"zoi:@main/freerdp",
			"zoi:@main/libei",
			"zoi:@main/libepoxy",
			"zoi:@main/libnotify",
			"zoi:@main/libvncserver",
			"zoi:@main/pipewire",
		},
	},
})

local src = "gnome-remote-desktop-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i ../0001-Lock-user-account.patch
			patch -d "$SRC" -Np1 -i ../0002-build-without-fdk-aac.patch
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dtests=false", "-Dvnc=true", "-Drdp=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged daemon, its units, the locked system user, the polkit
	-- data and the tools; RDP built without FDK AAC.
	sh.run([[
		test -x "$ROOT/usr/lib/gnome-remote-desktop-daemon"
		test -x "$ROOT/usr/bin/grdctl"
		for u in gnome-remote-desktop.service gnome-remote-desktop-headless.service \
			gnome-remote-desktop-handover.service; do
			test -f "$ROOT/usr/lib/systemd/user/$u"
		done
		test -f "$ROOT/usr/lib/systemd/system/gnome-remote-desktop.service"
		grep -q "^u! gnome-remote-desktop" "$ROOT"/usr/lib/sysusers.d/*.conf
		readelf -d "$ROOT/usr/lib/gnome-remote-desktop-daemon" | grep -q 'libfreerdp-server3'
		readelf -d "$ROOT/usr/lib/gnome-remote-desktop-daemon" | grep -q 'libvncserver'
		if readelf -d "$ROOT/usr/lib/gnome-remote-desktop-daemon" | grep -q 'libfdk-aac'; then
			exit 1
		fi
		ls "$ROOT"/usr/share/man/man1/grdctl.1* >/dev/null
	]])
	return true
end
