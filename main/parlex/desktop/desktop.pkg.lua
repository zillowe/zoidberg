local version = ZOI.VERSION or "2026.12"

-- The Parlex Linux desktops (KDE Plasma and GNOME, on Wayland), as package
-- sets: what a desktop installation gets and what its live ISO boots,
-- following Fedora 45's KDE Plasma and Workstation editions. A separate
-- recipe from @core/parlex (the bootable base every installation gets),
-- since these sets are made of main packages and their shared settings
-- need hooks of their own. Sub-packages:
--   main:        the desktops' shared base: networking (NetworkManager with
--                its VPN plug-ins, ModemManager), sound and video
--                (PipeWire, GStreamer), printing and scanning, Bluetooth,
--                Zoi's Software Center, Flatpak and its portals, fonts,
--                accessibility (Orca),
--                firmware updates (fwupd), power and hardware services,
--                virtual machine guest agents, the Parlex boot menu
--                themes, and the settings Fedora's
--                desktops have: chrony (with NTS) instead of
--                systemd-timesyncd, cronie, kmscon on the virtual consoles,
--                Avahi with nss-mdns resolving .local names,
--                systemd-resolved as NetworkManager's resolver, and
--                firewalld with a zone of its own as the default
--   plasma-live: KDE Plasma, Plasma Login Manager, Fcitx 5 and the core
--                KDE applications: the Plasma live ISO's set
--   plasma:      plasma-live and the applications Fedora's KDE edition
--                installs (LibreOffice, Kontact, games, ...): what the
--                installer's plasma profile installs
--   gnome-live:  GNOME, GDM, IBus and the core GNOME applications: the
--                GNOME live ISO's set
--   gnome:       gnome-live and the applications Fedora Workstation
--                installs (LibreOffice, ...): the installer's gnome profile
-- The live sets leave out the large applications, which the installer
-- installs from the registry. The full sets add Fedora's standard tools
-- and AppManager.
--
-- The live sets also have what puts the Software Center into their desktop's
-- favourites, where Plasma and GNOME have Discover and GNOME Software. Those
-- two are packages of their own (@main/kde/discover and
-- @main/gnome/gnome-software) that neither desktop installs.
--
-- The other settings, all in main:
-- - A systemd preset file (presets decide which units `systemctl preset`
--   enables, as Fedora's 90-default.preset does), applied to its units on
--   first install. A system.lua (or the installer's profile) enables the
--   same units and the display manager.
-- - `mdns_minimal [NOTFOUND=return]` before `resolve` on the hosts line of
--   /etc/nsswitch.conf (@core/filesystem's file, which keeps the change as
--   an edited configuration file), as Fedora's nss-mdns does; removing
--   main takes it out again.
-- - systemd-resolved, as on Fedora: /etc/resolv.conf becomes a link to its
--   stub resolver (when it is @core/filesystem's empty placeholder,
--   missing, or NetworkManager's), so NetworkManager hands it the DNS
--   servers (NetworkManager picks dns=systemd-resolved by itself then),
--   and a resolved.conf.d drop-in leaves mDNS to Avahi (MulticastDNS=no,
--   LLMNR=resolve, Fedora's build defaults). The link stays when main is
--   removed.
-- - firewalld's parlex-desktop zone (SSH, KDE Connect, mDNS and the Samba
--   client; no open port ranges, unlike Fedora's FedoraWorkstation zone),
--   made the default zone in /etc/firewalld/firewalld.conf with
--   IPv6_rpfilter=loose, as Fedora's Workstation and KDE editions set
--   them, while the file still has firewalld's defaults; removing main
--   puts them back.

metadata({
	name = "desktop",
	repo = "main/parlex",
	version = version,
	revision = "8",
	description = "Package sets for the Parlex Linux desktops (KDE Plasma and GNOME)",
	website = "https://zillowe.qzz.io/docs/parlex/linux",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	replaces = { "@main/parlex-desktop<=2026.12" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	type = "collection",
	types = { "source" },
	zoios = true,
	sub_packages = { "main", "plasma-live", "plasma", "gnome-live", "gnome" },
	main_subs = { "main" },
	tags = { "meta", "parlex", "distribution", "desktop", "plasma", "gnome" },
})

-- Appends the lists in ... to a new list.
local function concat(...)
	local out = {}
	for _, list in ipairs({ ... }) do
		for _, item in ipairs(list) do
			table.insert(out, item)
		end
	end
	return out
end

-- main: what both desktops share.
local base = {
	-- Kept as Fedora's desktops keep them (the preset file enables them):
	-- the clock with NTS, cron, mDNS, the KMS console.
	"zoi:@core/systemd",
	"zoi:@main/chrony",
	"zoi:@main/cronie",
	"zoi:@main/avahi",
	"zoi:@main/nss-mdns",
	"zoi:@main/kmscon",
	-- The firewall (enabled, with the parlex-desktop zone as its default).
	"zoi:@main/firewalld",
	-- Networking: NetworkManager (Wi-Fi through wpa_supplicant, mobile
	-- broadband, shared connections through dnsmasq) and its VPN plug-ins
	-- (WireGuard is built in). The desktops' own settings edit them.
	"zoi:@core/networkmanager",
	"zoi:@core/modemmanager",
	"zoi:@core/wpa_supplicant",
	"zoi:@core/wireless-regdb",
	"zoi:@core/mobile-broadband-provider-info",
	"zoi:@core/usb_modeswitch",
	"zoi:@core/dnsmasq",
	"zoi:@core/networkmanager/fortisslvpn",
	"zoi:@core/networkmanager/l2tp",
	-- strongSwan, not Libreswan: both install ipsec and /etc/ipsec.conf, so
	-- they conflict. strongSwan's plugin is the usual IKEv2 client and gives
	-- L2TP its IPsec. For Libreswan, uninstall strongswan and
	-- networkmanager-strongswan, then install networkmanager-libreswan.
	"zoi:@core/networkmanager/openconnect",
	"zoi:@core/networkmanager/openvpn",
	"zoi:@core/networkmanager/pptp",
	"zoi:@core/networkmanager/ssh",
	"zoi:@core/networkmanager/sstp",
	"zoi:@core/networkmanager/strongswan",
	"zoi:@core/networkmanager/vpnc",
	-- Sound: PipeWire for ALSA, PulseAudio and JACK clients, Bluetooth
	-- audio, AirPlay and network sinks, with WirePlumber; realtime
	-- scheduling, the ALSA tools, and the firmware and use-case files that
	-- laptops' sound cards need.
	"zoi:@main/pipewire",
	"zoi:@main/pipewire:audio",
	"zoi:@main/pipewire:alsa",
	"zoi:@main/pipewire:pulse",
	"zoi:@main/pipewire:jack",
	"zoi:@main/pipewire:zeroconf",
	"zoi:@main/pipewire:gst-plugin",
	"zoi:@main/wireplumber",
	"zoi:@main/rtkit",
	"zoi:@core/alsa/utils",
	"zoi:@core/alsa/ucm-conf",
	"zoi:@core/alsa/sof-firmware",
	-- Video and codecs: Mesa (OpenGL, VA-API, and the AMD, Intel and
	-- nouveau Vulkan drivers), Intel's VA-API driver, and GStreamer with
	-- every plug-in set (FFmpeg's codecs through gst-libav, AV1 through
	-- dav1d).
	"zoi:@main/mesa",
	"zoi:@main/mesa:vulkan-radeon",
	"zoi:@main/mesa:vulkan-intel",
	"zoi:@main/mesa:vulkan-nouveau",
	"zoi:@core/vulkan-icd-loader",
	"zoi:@main/intel-media-driver",
	"zoi:@core/ffmpeg",
	"zoi:@main/gstreamer",
	"zoi:@main/gstreamer/gst-plugins-base",
	"zoi:@main/gstreamer/gst-plugins-good",
	"zoi:@main/gstreamer/gst-plugins-bad",
	"zoi:@main/gstreamer/gst-plugins-ugly",
	"zoi:@main/gstreamer/gst-libav",
	"zoi:@main/gstreamer/gst-plugin-dav1d",
	-- X11 programs, in an Xwayland server per session.
	"zoi:@main/xorg/xwayland",
	-- The boot: the Parlex themes for Limine's and GRUB's menus. The splash,
	-- Plymouth with the Parlex theme, is a choice in the installer (its boot
	-- screen), which names the packages itself. Where Plymouth is installed,
	-- the theme is needed, and with it Plymouth: a system from when the
	-- desktops required both keeps them, also with zoi autoremove.
	"(zoi:@main/parlex/plymouth-theme if zoi:@main/plymouth)",
	"zoi:@main/parlex/limine-theme",
	"zoi:@main/parlex/grub-theme",
	-- Bluetooth: the daemon, bluetoothctl, file transfer (OBEX) and
	-- printing to Bluetooth printers.
	"zoi:@core/bluez",
	"zoi:@core/bluez:utils",
	"zoi:@core/bluez:obex",
	"zoi:@core/bluez:cups",
	-- Printing and scanning: CUPS with driverless (IPP Everywhere, also
	-- over USB) printing, network printer discovery, the common drivers
	-- and text filters as Fedora's printing group; SANE with driverless
	-- (eSCL, WSD) scanning.
	"zoi:@main/cups",
	"zoi:@main/cups/filters",
	"zoi:@main/cups/browsed",
	"zoi:@main/cups/pk-helper",
	"zoi:@main/ghostscript",
	"zoi:@main/gutenprint",
	"zoi:@main/hplip",
	"zoi:@main/ipp-usb",
	"zoi:@main/mpage",
	"zoi:@main/paps",
	"zoi:@main/sane",
	"zoi:@main/sane-airscan",
	-- Flatpak and the desktop portals both desktops' sandboxed and GTK
	-- applications use.
	"zoi:@main/flatpak",
	"zoi:@main/xdg-desktop-portal",
	"zoi:@main/xdg-desktop-portal-gtk",
	"zoi:@main/xdg-user-dirs",
	"zoi:@main/xdg-utils",
	-- Zoi's Software Center, set up for Parlex Linux: the registry's
	-- packages, Flatpak's, updates and telling of them, undoing changes,
	-- and system.lua. It opens appstream: links and Flatpak's .flatpakref
	-- and .flatpakrepo files. Its name here, its logo and its
	-- front page are main's own files (files/software-center.yaml).
	"zoi:@core/zoi:software-center",
	-- Tray icons of GTK applications.
	"zoi:@main/libayatana-appindicator",
	-- Fonts, as Fedora's default fonts: Noto for most scripts, CJK and
	-- emoji, DejaVu, the metric-compatible Liberation fonts, STIX for math.
	"zoi:@main/fonts/noto-fonts",
	"zoi:@main/fonts/noto-fonts-cjk",
	"zoi:@main/fonts/noto-fonts-emoji",
	"zoi:@main/fonts/ttf-dejavu",
	"zoi:@main/fonts/ttf-liberation",
	"zoi:@main/fonts/otf-stix",
	-- Zeno, Parlex Linux's typeface: the installer and the boot themes use it.
	"zoi:@main/fonts/zeno",
	-- Spell checking (US English; other dictionaries are packages of their
	-- own).
	"zoi:@main/hunspell",
	"zoi:@main/hunspell-en",
	-- Accessibility: the Orca screen reader with speech and braille.
	"zoi:@main/gnome/orca",
	"zoi:@main/at-spi2-core",
	"zoi:@core/speech-dispatcher",
	"zoi:@core/espeak-ng",
	"zoi:@core/brltty",
	-- Firmware updates (LVFS), disks, power, sensors, graphics switching,
	-- Thunderbolt, fingerprint readers, color profiles, Intel's thermal
	-- daemon (it stays idle on other CPUs).
	"zoi:@main/fwupd",
	"zoi:@main/udisks2",
	"zoi:@main/udisks2:btrfs",
	"zoi:@main/upower",
	"zoi:@main/power-profiles-daemon",
	"zoi:@main/iio-sensor-proxy",
	"zoi:@main/switcheroo-control",
	"zoi:@main/bolt",
	"zoi:@main/fprintd",
	"zoi:@main/colord",
	"zoi:@main/thermald",
	-- Phones and media players (MTP, iOS).
	"zoi:@main/usbmuxd",
	-- Windows shares, for the file managers.
	"zoi:@main/samba:smbclient",
	-- Guest agents, as Fedora's guest-desktop-agents group: each starts
	-- only in its own hypervisor (QEMU/KVM with SPICE, VMware, Hyper-V).
	"zoi:@core/qemu-guest-agent",
	"zoi:@main/spice/vdagent",
	"zoi:@core/open-vm-tools",
	"zoi:@core/open-vm-tools:desktop",
	"zoi:@core/linux/tools:hyperv",
}

-- plasma-live: KDE Plasma and the core applications.
local plasma_live = {
	"zoi:@main/parlex/desktop:main",
	-- The workspace, its compositor and the login manager (no X server),
	-- with Plasma Setup for an installed system's first boot.
	"zoi:@main/kde/plasma/desktop",
	"zoi:@main/kde/plasma/workspace",
	"zoi:@main/kde/plasma/workspace-wallpapers",
	"zoi:@main/kde/kwin",
	"zoi:@main/kde/plasma/login-manager",
	"zoi:@main/kde/plasma/setup",
	"zoi:@main/kde/kscreen",
	"zoi:@main/kde/kscreenlocker",
	"zoi:@main/kde/powerdevil",
	"zoi:@main/kde/plasma/nm",
	"zoi:@main/kde/plasma/pa",
	"zoi:@main/kde/bluedevil",
	"zoi:@main/kde/systemsettings",
	"zoi:@main/kde/kinfocenter",
	"zoi:@main/kde/kmenuedit",
	"zoi:@main/kde/khelpcenter",
	"zoi:@main/kde/kdeplasma-addons",
	"zoi:@main/kde/plasma/integration",
	"zoi:@main/kde/plasma/browser-integration",
	"zoi:@main/kde/plasma/systemmonitor",
	"zoi:@main/kde/plasma/disks",
	"zoi:@main/kde/plasma/thunderbolt",
	"zoi:@main/kde/plasma/vault",
	"zoi:@main/kde/plasma/welcome",
	"zoi:@main/kde/plasma/firewall",
	"zoi:@main/kde/print-manager",
	-- Choosing the splash, where there is one.
	"(zoi:@main/kde/plymouth-kcm if zoi:@main/plymouth)",
	"zoi:@main/kde/xdg-desktop-portal-kde",
	"zoi:@main/kde/polkit-kde-agent",
	"zoi:@main/kde/kwallet-pam",
	"zoi:@main/kde/kwalletmanager",
	"zoi:@main/kde/ksshaskpass",
	"zoi:@core/pinentry:qt",
	"zoi:@main/kde/kde-cli-tools",
	"zoi:@main/kde/kdialog",
	"zoi:@main/kde/drkonqi",
	"zoi:@main/kde/kde-inotify-survey",
	-- The look: Breeze for Qt, GTK and the cursor, the sounds.
	"zoi:@main/kde/breeze",
	"zoi:@main/kde/breeze:cursors",
	"zoi:@main/kde/breeze-gtk",
	"zoi:@main/kde/breeze-icons",
	"zoi:@main/kde/kde-gtk-config",
	"zoi:@main/kde/aurorae",
	"zoi:@main/kde/ocean-sound-theme",
	"zoi:@main/fonts/ttf-hack",
	-- Files: KIO's network and archive workers, admin:// and FUSE access,
	-- the file index and search, thumbnails, DNS-SD browsing.
	"zoi:@main/kde/kio/extras",
	"zoi:@main/kde/kio/admin",
	"zoi:@main/kde/kio/fuse",
	"zoi:@main/kde/kdnssd",
	"zoi:@main/kde/baloo",
	"zoi:@main/kde/ffmpegthumbs",
	"zoi:@main/kde/kdegraphics-thumbnailers",
	"zoi:@main/kde/kimageformats",
	"zoi:@main/kde/qt6/imageformats",
	-- Flatpak's settings module (permissions).
	"zoi:@main/kde/flatpak-kcm",
	-- Phone integration.
	"zoi:@main/kde/kdeconnect",
	-- Input methods: Fcitx 5 with its Qt and GTK modules, its settings
	-- module, and engines for Chinese, Japanese, Korean, Chinese
	-- (Zhuyin) and the m17n scripts (Fedora's KDE edition uses IBus, but
	-- Plasma's Wayland session integrates Fcitx 5: files/kwinrc).
	"zoi:@main/fcitx5",
	"zoi:@main/fcitx5/qt",
	"zoi:@main/fcitx5/gtk:gtk3",
	"zoi:@main/fcitx5/gtk:gtk4",
	"zoi:@main/kde/fcitx5-configtool",
	"zoi:@main/fcitx5/chinese-addons",
	"zoi:@main/fcitx5/anthy",
	"zoi:@main/fcitx5/hangul",
	"zoi:@main/fcitx5/chewing",
	"zoi:@main/fcitx5/m17n",
	-- Sound and video for KDE applications (Phonon's VLC back end, as
	-- Fedora).
	"zoi:@main/kde/phonon-qt6-vlc",
	-- The core applications.
	"zoi:@main/firefox",
	"zoi:@main/kde/dolphin",
	"zoi:@main/kde/konsole",
	"zoi:@main/kde/kate",
	"zoi:@main/kde/ark",
	"zoi:@main/kde/spectacle",
	"zoi:@main/kde/okular",
	"zoi:@main/kde/gwenview",
	"zoi:@main/kde/elisa",
	"zoi:@main/kde/dragon",
	"zoi:@main/kde/kcalc",
	"zoi:@main/kde/kcharselect",
	"zoi:@main/kde/kfind",
	"zoi:@main/kde/filelight",
	"zoi:@main/kde/partitionmanager",
}

-- gnome-live: GNOME and the core applications (Fedora Workstation's
-- gnome-desktop group).
local gnome_live = {
	"zoi:@main/parlex/desktop:main",
	-- The shell, its session and settings, the login manager and the
	-- first-boot setup (GDM starts it on a system without users; it asks
	-- the per-user questions at the first login).
	"zoi:@main/gnome/gnome-shell",
	"zoi:@main/gnome/mutter",
	"zoi:@main/gnome/gnome-session",
	"zoi:@main/gnome/gnome-settings-daemon",
	"zoi:@main/gnome/gnome-control-center",
	"zoi:@main/gnome/gdm",
	"zoi:@main/gnome/gnome-initial-setup",
	"zoi:@main/gnome/gnome-tour",
	"zoi:@main/gnome/gnome-keyring",
	"zoi:@main/gnome/gnome-backgrounds",
	"zoi:@main/gnome/gnome-bluetooth-3.0",
	"zoi:@main/gnome/gnome-color-manager",
	"zoi:@main/gnome/gnome-remote-desktop",
	"zoi:@main/gnome/gnome-user-share",
	"zoi:@main/gnome/gnome-user-docs",
	"zoi:@main/gnome/yelp",
	"zoi:@main/gnome/xdg-desktop-portal-gnome",
	"zoi:@main/gnome/xdg-user-dirs-gtk",
	"zoi:@main/gnome/adwaita-icon-theme",
	"zoi:@main/gnome/tecla",
	"zoi:@main/dconf",
	"zoi:@main/glib-networking",
	"zoi:@main/geoclue",
	"zoi:@main/fonts/adwaita-fonts",
	"zoi:@main/fonts/cantarell-fonts",
	-- GTK's window frames for programs that draw none themselves (SDL, mpv):
	-- Mutter draws none for them.
	"zoi:@main/libdecor:gtk",
	-- The VPN plug-ins' GNOME settings.
	"zoi:@core/networkmanager/fortisslvpn:gnome",
	"zoi:@core/networkmanager/l2tp:gnome",
	"zoi:@core/networkmanager/openconnect:gnome",
	"zoi:@core/networkmanager/openvpn:gnome",
	"zoi:@core/networkmanager/pptp:gnome",
	"zoi:@core/networkmanager/ssh:gnome",
	"zoi:@core/networkmanager/sstp:gnome",
	"zoi:@core/networkmanager/strongswan:gnome",
	"zoi:@core/networkmanager/vpnc:gnome",
	"zoi:@core/pinentry:gnome3",
	-- Files: GVfs's back ends (phones, cameras, online accounts, Windows
	-- shares and discovery), the file index and search, previews.
	"zoi:@main/gnome/nautilus",
	"zoi:@main/gnome/gvfs",
	"zoi:@main/gnome/gvfs:afc",
	"zoi:@main/gnome/gvfs:dnssd",
	"zoi:@main/gnome/gvfs:goa",
	"zoi:@main/gnome/gvfs:gphoto2",
	"zoi:@main/gnome/gvfs:mtp",
	"zoi:@main/gnome/gvfs:smb",
	"zoi:@main/gnome/gvfs:wsdd",
	"zoi:@main/gnome/localsearch",
	"zoi:@main/gnome/tinysparql",
	"zoi:@main/gnome/sushi",
	-- Input methods: IBus with its GTK modules and the engines Fedora's
	-- workstation-product group installs: Japanese (Anthy), Chinese
	-- (Pinyin, and Zhuyin with Chewing), Korean (Hangul), the m17n
	-- scripts, and typing-booster's word completion.
	"zoi:@main/ibus",
	"zoi:@main/ibus:gtk3",
	"zoi:@main/ibus:gtk4",
	"zoi:@main/ibus/anthy",
	"zoi:@main/ibus/chewing",
	"zoi:@main/ibus/hangul",
	"zoi:@main/ibus/libpinyin",
	"zoi:@main/ibus/m17n",
	"zoi:@main/ibus/typing-booster",
	-- The core applications (GNOME Console as the terminal: Fedora's
	-- Ptyxis is not packaged).
	"zoi:@main/firefox",
	"zoi:@main/gnome/gnome-console",
	"zoi:@main/gnome/gnome-text-editor",
	"zoi:@main/gnome/papers",
	"zoi:@main/gnome/loupe",
	"zoi:@main/gnome/showtime",
	"zoi:@main/gnome/decibels",
	"zoi:@main/gnome/snapshot",
	"zoi:@main/gnome/simple-scan",
	"zoi:@main/gnome/baobab",
	"zoi:@main/gnome/gnome-calculator",
	"zoi:@main/gnome/gnome-calendar",
	"zoi:@main/gnome/gnome-characters",
	"zoi:@main/gnome/gnome-clocks",
	"zoi:@main/gnome/gnome-connections",
	"zoi:@main/gnome/gnome-contacts",
	"zoi:@main/gnome/gnome-disk-utility",
	"zoi:@main/gnome/gnome-font-viewer",
	"zoi:@main/gnome/gnome-logs",
	"zoi:@main/gnome/gnome-maps",
	"zoi:@main/gnome/gnome-system-monitor",
	"zoi:@main/gnome/gnome-weather",
}

-- What both full sets add: Fedora's standard tools, containers,
-- LibreOffice's fonts, dictionaries and Java runtime (Base and its
-- wizards), and AppImages.
local full = {
	"zoi:@main/toolbox",
	"zoi:@main/fonts/ttf-carlito",
	"zoi:@main/fonts/ttf-caladea",
	"zoi:@main/fonts/ttf-opensans",
	"zoi:@main/hyphen:en",
	"zoi:@main/mythes",
	"zoi:@main/mythes-en",
	"zoi:@main/libreoffice",
	"zoi:@main/jdk-openjdk:jre",
	"zoi:@main/at",
	"zoi:@core/bash-completion",
	"zoi:@core/bind:tools",
	"zoi:@main/cifs-utils",
	"zoi:@main/compsize",
	"zoi:@main/dos2unix",
	"zoi:@core/ethtool",
	"zoi:@core/exfatprogs",
	"zoi:@main/gamemode",
	"zoi:@core/git",
	"zoi:@main/iptstate",
	"zoi:@main/irqbalance",
	"zoi:@core/logrotate",
	"zoi:@main/lrzsz",
	"zoi:@core/lsof",
	"zoi:@main/mailcap",
	"zoi:@core/man-pages",
	"zoi:@main/mcelog",
	"zoi:@core/mtr",
	"zoi:@core/nfs-utils",
	"zoi:@core/ntfs-3g",
	"zoi:@main/opensc",
	"zoi:@main/ccid",
	"zoi:@main/pinfo",
	"zoi:@main/plocate",
	"zoi:@main/acct",
	"zoi:@core/rsync",
	"zoi:@core/smartmontools",
	"zoi:@main/symlinks",
	"zoi:@core/tcpdump",
	"zoi:@main/time",
	"zoi:@main/traceroute",
	"zoi:@main/tree",
	"zoi:@core/unzip",
	"zoi:@core/usbutils",
	"zoi:@core/wget",
	"zoi:@main/whois",
	"zoi:@main/words",
	"zoi:@main/zip",
	-- AppImages: opening one offers to install it. FUSE 2 runs those made
	-- with the older runtime, which can't use FUSE 3.
	"zoi:@main/appmanager",
	"zoi:@core/fuse2",
}

-- plasma: the rest of Fedora 45's KDE edition (its kde-desktop, kde-apps,
-- kde-media and kde-pim groups, as its image installs them: without
-- digiKam, K3b, Krusader and KTorrent).
local plasma = {
	"zoi:@main/parlex/desktop:plasma-live",
	"zoi:@main/libreoffice:kf6",
	-- Online accounts (Google Drive in Dolphin).
	"zoi:@main/kde/kaccounts-integration",
	"zoi:@main/kde/kaccounts-providers",
	"zoi:@main/kde/signon-kwallet-extension",
	"zoi:@main/kde/kio/gdrive",
	-- Remote desktop, sharing and network.
	"zoi:@main/kde/krdp",
	"zoi:@main/kde/krfb",
	"zoi:@main/kde/krdc",
	"zoi:@main/kde/kdenetwork-filesharing",
	"zoi:@main/kde/neochat",
	"zoi:@main/kde/kunifiedpush",
	-- Personal information management.
	"zoi:@main/kde/kontact",
	"zoi:@main/kde/kmail",
	"zoi:@main/kde/korganizer",
	"zoi:@main/kde/kaddressbook",
	"zoi:@main/kde/akregator",
	"zoi:@main/kde/kleopatra",
	"zoi:@main/kde/kdepim-addons",
	"zoi:@main/kde/kdepim-runtime",
	"zoi:@main/kde/grantlee-editor",
	-- Graphics, multimedia, scanning.
	"zoi:@main/kde/kolourpaint",
	"zoi:@main/kde/kamoso",
	"zoi:@main/kde/kamera",
	"zoi:@main/kde/audiocd-kio",
	"zoi:@main/kde/colord-kde",
	"zoi:@main/kde/skanpage",
	-- Utilities, accessibility and games.
	"zoi:@main/kde/qrca",
	"zoi:@main/kde/keditbookmarks",
	"zoi:@main/kde/kdebugsettings",
	"zoi:@main/kde/kjournald",
	"zoi:@main/kde/kmouth",
	"zoi:@main/kde/kmahjongg",
	"zoi:@main/kde/kmines",
	"zoi:@main/kde/kpat",
}

-- gnome: the rest of Fedora 45 Workstation, and GNOME Firmware (fwupd's
-- graphical front end).
local gnome = {
	"zoi:@main/parlex/desktop:gnome-live",
	"zoi:@main/libreoffice:gtk3",
	"zoi:@main/gnome/gnome-firmware",
}

dependencies({
	runtime = {
		-- Top-level dependencies would apply to every sub-package.
		sub_packages = {
			main = {
				required = base,
				optional = {
					"zoi:@extra/virtualbox/guest-utils:VirtualBox guest additions (shared folders, clipboard, display resizing)",
				},
			},
			["plasma-live"] = { required = plasma_live },
			plasma = { required = concat(plasma, full) },
			["gnome-live"] = { required = gnome_live },
			gnome = { required = concat(gnome, full) },
		},
	},
})

-- The preset file also marks the settings as main's: the hooks only add
-- the hosts entry while it is installed, and take it out once it is gone.
local preset = "/usr/lib/systemd/system-preset/80-parlex-desktop.preset"

-- Leaves a hook when this install replaces @main/parlex-desktop (the old
-- name, removed only afterwards): that is an update for the user, whose own
-- choice of services and firewall zone stays, as on any other update.
local unless_moved = [=[
for d in /var/lib/zoi/pkgs/store/*-parlex-desktop; do
	[ ! -d "$d" ] || exit 0
done
]=]

-- Adds mdns_minimal [NOTFOUND=return] before resolve (or else dns) on the
-- hosts line, unless an mdns module is already there. (Level-1 long
-- strings: the bracket expressions hold "]]".)
local nsswitch_add = [=[
f=/etc/nsswitch.conf
if [ -e ]=] .. preset .. [=[ ] && [ -f "$f" ]; then
	sed -i -E '/^hosts:/{/[[:space:]]mdns(4|6)?(_minimal)?([[:space:]]|$)/b;s/[[:space:]]resolve([[:space:]]|$)/ mdns_minimal [NOTFOUND=return] resolve\1/;t;s/[[:space:]]dns([[:space:]]|$)/ mdns_minimal [NOTFOUND=return] dns\1/}' "$f"
fi
]=]

-- Takes out what nsswitch_add added, once main is removed.
local nsswitch_remove = [=[
f=/etc/nsswitch.conf
if [ ! -e ]=] .. preset .. [=[ ] && [ -f "$f" ]; then
	sed -i -E '/^hosts:/s/ mdns_minimal \[NOTFOUND=return\]//' "$f"
fi
]=]

-- Points /etc/resolv.conf at systemd-resolved's stub resolver, as
-- Fedora's systemd-resolved does, when it is missing, @core/filesystem's
-- placeholder (comments only), or NetworkManager's (its file or its link
-- into /run/NetworkManager); a resolv.conf of the administrator's own is
-- left alone. The link points into /run, so it only resolves on the
-- running system.
local resolv_link = [=[
r=/etc/resolv.conf
if [ -e ]=] .. preset .. [=[ ]; then
	replace=0
	if [ -L "$r" ]; then
		case "$(readlink "$r")" in */run/NetworkManager/*) replace=1 ;; esac
	elif [ ! -e "$r" ]; then
		replace=1
	elif ! grep -qv '^[[:space:]]*\(#.*\)\{0,1\}$' "$r" ||
		head -n 1 "$r" | grep -q '^# Generated by NetworkManager'; then
		replace=1
	fi
	if [ "$replace" = 1 ]; then
		ln -sfn ../run/systemd/resolve/stub-resolv.conf "$r"
	fi
fi
]=]

-- Makes the parlex-desktop zone firewalld's default, with loose IPv6
-- reverse path filtering (Fedora's Workstation setting), while
-- firewalld.conf still names firewalld's default zone (an administrator's
-- choice is kept).
local firewall_add = [=[
c=/etc/firewalld/firewalld.conf
if [ -e ]=] .. preset .. [=[ ] && [ -f "$c" ] && grep -qx 'DefaultZone=public' "$c"; then
	sed -i -e 's/^DefaultZone=public$/DefaultZone=parlex-desktop/' \
		-e 's/^IPv6_rpfilter=\(yes\|strict\)$/IPv6_rpfilter=loose/' "$c"
fi
]=]

-- Puts firewalld's defaults back once main (and its zone) is removed.
local firewall_remove = [=[
c=/etc/firewalld/firewalld.conf
if [ ! -e ]=] .. preset .. [=[ ] && [ -f "$c" ] && grep -qx 'DefaultZone=parlex-desktop' "$c"; then
	sed -i -e 's/^DefaultZone=parlex-desktop$/DefaultZone=public/' \
		-e 's/^IPv6_rpfilter=loose$/IPv6_rpfilter=strict/' "$c"
fi
]=]

-- Enables or disables main's units as the preset file says, as Fedora's
-- %systemd_post does on a package's first install (without a daemon
-- reload; they apply from the next boot). Like Fedora's, a failure is not
-- fatal: system.lua and the installer enable the same units.
local apply_preset = [[
if [ -e ]] .. preset .. [[ ] && command -v systemctl >/dev/null; then
	systemctl --no-reload preset chronyd.service systemd-timesyncd.service \
		cronie.service avahi-daemon.service avahi-daemon.socket \
		systemd-resolved.service firewalld.service bluetooth.service \
		cups.socket kmsconvt@.service getty@.service NetworkManager.service \
		cups-browsed.service fstrim.timer fwupd-refresh.timer \
		thermald.service smartd.service systemd-oomd.service || :
fi
]]

hooks({
	post_install = {
		unless_moved .. nsswitch_add,
		unless_moved .. resolv_link,
		unless_moved .. firewall_add,
		unless_moved .. apply_preset,
	},
	post_remove = { nsswitch_remove, firewall_remove },
})

function prepare()
	-- Meta-package / collection definition
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "plasma-live" then
		cmd(
			[[
			install -Dm644 "$PKGLUADIR/files/kicker-extra-favoritesrc" \
				"$ROOT/etc/xdg/kicker-extra-favoritesrc"
			install -Dm644 "$PKGLUADIR/files/kwinrc" "$ROOT/etc/xdg/kwinrc"
			install -Dm644 "$PKGLUADIR/files/parlex-software-center.js" \
				"$ROOT/usr/share/plasma/shells/org.kde.plasma.desktop/contents/updates/parlex-software-center.js"
		]],
			{ check = true }
		)
	elseif sub == "gnome-live" then
		cmd(
			[[
			install -Dm644 "$PKGLUADIR/files/20-parlex-desktop.gschema.override" \
				"$ROOT/usr/share/glib-2.0/schemas/20-parlex-desktop.gschema.override"
		]],
			{ check = true }
		)
	end
	if sub ~= "main" then
		-- The sets: their dependencies are the content.
		return
	end
	cmd(
		[[
		install -Dm644 "$PKGLUADIR/files/80-parlex-desktop.preset" \
			"$ROOT/usr/lib/systemd/system-preset/80-parlex-desktop.preset"
		install -Dm644 "$PKGLUADIR/files/50-parlex-desktop.conf" \
			"$ROOT/usr/lib/systemd/resolved.conf.d/50-parlex-desktop.conf"
		install -Dm644 "$PKGLUADIR/files/parlex-desktop.xml" \
			"$ROOT/usr/lib/firewalld/zones/parlex-desktop.xml"
		# The Software Center's. An administrator's
		# /etc/zoi-software-center/config.yaml is used instead.
		install -Dm644 "$PKGLUADIR/files/software-center.yaml" \
			"$ROOT/usr/share/zoi-software-center/config.yaml"
		# What opens package files, where other programs can too.
		install -Dm644 "$PKGLUADIR/files/mimeapps.list" \
			"$ROOT/usr/share/applications/mimeapps.list"
		install -Dm644 "$PKGLUADIR/files/software-center-light.svg" \
			"$ROOT/usr/share/zoi-software-center/logo-light.svg"
		install -Dm644 "$PKGLUADIR/files/50-zoi-software-center.conf" \
			"$ROOT/usr/lib/systemd/user/timers.target.d/50-zoi-software-center.conf"
	]],
		{ check = true }
	)
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- The Software Center is what they have.
	for _, set in ipairs({ base, plasma_live, gnome_live, full, plasma, gnome }) do
		for _, dep in ipairs(set) do
			assert(dep ~= "zoi:@main/kde/discover" and dep ~= "zoi:@main/gnome/gnome-software", dep)
		end
	end
	if sub == "plasma-live" then
		cmd(
			[[
			grep -qx 'Append=org.zillowe.SoftwareCenter.desktop' "$ROOT/etc/xdg/kicker-extra-favoritesrc"
			grep -qx 'InputMethod=/usr/share/applications/fcitx5-wayland-launcher.desktop' "$ROOT/etc/xdg/kwinrc"
			test -s "$ROOT/usr/share/plasma/shells/org.kde.plasma.desktop/contents/updates/parlex-software-center.js"
		]],
			{ check = true }
		)
	elseif sub == "gnome-live" then
		cmd(
			[[grep -q "'org.zillowe.SoftwareCenter.desktop'" "$ROOT/usr/share/glib-2.0/schemas/20-parlex-desktop.gschema.override"]],
			{ check = true }
		)
	end
	if sub == "main" then
		cmd(
			[[
			p="$ROOT/usr/lib/systemd/system-preset/80-parlex-desktop.preset"
			grep -qx 'enable chronyd.service' "$p"
			grep -qx 'disable systemd-timesyncd.service' "$p"
			grep -qx 'enable kmsconvt@.service' "$p"
			grep -qx 'enable systemd-resolved.service' "$p"
			grep -qx 'enable firewalld.service' "$p"
			grep -qx 'enable NetworkManager.service' "$p"
			grep -qx 'enable fstrim.timer' "$p"
			grep -qx 'enable thermald.service' "$p"
			grep -qx 'enable smartd.service' "$p"
			grep -qx 'enable systemd-oomd.service' "$p"
			grep -qx 'disable cups-browsed.service' "$p"
			grep -qx 'MulticastDNS=no' "$ROOT/usr/lib/systemd/resolved.conf.d/50-parlex-desktop.conf"
			z="$ROOT/usr/lib/firewalld/zones/parlex-desktop.xml"
			for s in dhcpv6-client kdeconnect mdns samba-client ssh; do
				grep -q "<service name=\"$s\"/>" "$z"
			done
			! grep -q '<port ' "$z"
			c="$ROOT/usr/share/zoi-software-center"
			grep -qx 'distribution: Parlex Linux' "$c/config.yaml"
			grep -qx 'application/x-zpa=org.zillowe.SoftwareCenter.desktop' \
				"$ROOT/usr/share/applications/mimeapps.list"
			test -s "$ROOT$(sed -n 's/^logo_light: //p' "$c/config.yaml")"
			grep -qx 'Wants=zoi-software-center-notify.timer' \
				"$ROOT/usr/lib/systemd/user/timers.target.d/50-zoi-software-center.conf"
		]],
			{ check = true }
		)
	end
	return true
end
