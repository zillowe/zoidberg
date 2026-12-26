local version = ZOI.VERSION or "1.6.12"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the 1.6.12 tag; the hash matches Gentoo's Manifest.
-- Arch Linux builds the same tag from git. Upstream signs nothing.
local sha512 =
	"c8596bbc7654803ff9fcde73cc0094ff58420b82ddd6760f8ce7571441edfabb4e233b703dd8d2f61205cc83caddc697051520d5894cecda08b9870344fb7cc0"

-- As Arch Linux builds it: no bundled session manager (WirePlumber is
-- @main/wireplumber), the JACK library replacement with its headers, the
-- system service, the manual pages and udev rules in /usr/lib/udev, without
-- the rlimits file or snap support, with SELinux as Fedora. Split as Arch Linux splits it
-- (Arch's package names in brackets):
--   main:            the daemon, pw-cli and the other tools, the
--                    configuration and the user units [pipewire]
--   libs:            libpipewire, the SPA support plugins and the modules
--                    everything uses [libpipewire]
--   dev:             the headers, libpipewire-0.3.so and pkg-config files
--   audio:           ALSA, Bluetooth (SBC, aptX, LDAC, LC3, Opus, G.722,
--                    spandsp PLC), the filter graph (LV2, LADSPA, sofa,
--                    EBU R128, FFTW), WebRTC echo cancelling, RTP and AES67,
--                    pw-cat [pipewire-audio]
--   alsa:            routes ALSA's default device to PipeWire
--                    [pipewire-alsa]
--   pulse:           pipewire-pulse, the PulseAudio server replacement
--                    [pipewire-pulse]; conflicts with @core/pulseaudio's
--                    daemon (its libpulse client library still serves)
--   jack:            libjack, libjackserver and libjacknet replacements and
--                    pw-jack [pipewire-jack]. A choice: it conflicts with
--                    @core/jack2 (both ship libjack.so.0), so a system
--                    has either JACK2 or PipeWire's JACK.
--   jack-client:     PipeWire as a client of a running JACK2 server
--                    [pipewire-jack-client]; conflicts with jack
--   netjack2:        netJACK2 driver and manager modules
--   roc:             the ROC sink and source modules, network audio
--                    streaming (@main/roc-toolkit) [pipewire-roc]
--   ffado:           the FireWire (FFADO) driver module
--   v4l2:            pw-v4l2, the V4L2 interceptor
--   x11-bell:        the X11 bell module (libcanberra)
--   zeroconf:        Avahi discovery, RAOP (AirPlay), RTP sessions and
--                    Snapcast [pipewire-zeroconf]
--   system-services: the system-wide daemon units and its pipewire user
--                    (not recommended, as Arch)
--   alsa-card-profiles: the ALSA card profiles and udev rules
--   gst-plugin:      the GStreamer source, sink and device provider
--                    [gst-plugin-pipewire]
--   libcamera:       the libcamera SPA plugin, for cameras behind complex
--                    ISPs (@main/libcamera) [pipewire-libcamera]
--   onnx:            the filter graph's ONNX plugin, running ONNX models
--                    in filter chains (@main/onnxruntime) [pipewire-onnx]
--   docs:            the API documentation and manual (Doxygen, with
--                    Graphviz's graphs) [pipewire-docs]
-- Left off, as Zoidberg lacks what they need: the AAC Bluetooth codec
-- (fdk-aac is non-free: @extra/pipewire-aac builds that codec plug-in
-- alone, and audio lists it as optional), and LC3plus and the
-- LDAC decoder (not packaged, as in Arch). The SDL2 examples are not built
-- either: Arch Linux builds them but installs none (only installed tests
-- would ship them), so @core/sdl2-compat would add nothing.
-- pipewire.socket and pipewire-pulse.socket are enabled for every user in
-- the vendor sockets.target.wants, as Arch Linux's install scripts do with
-- systemctl --global enable.

-- First build: while true, the alsa, pulse, jack, v4l2 and gst-plugin
-- sub-packages go without their runtime dependency on @main/wireplumber
-- (nothing changes in the build: the session manager is not a build
-- input). WirePlumber builds against this package, so installing it
-- for its build would need WirePlumber first, a cycle among packages
-- never published before.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "pipewire",
	repo = "main",
	version = version,
	revision = "7",
	debug = { sub_package = true },
	description = "Low-latency audio and video router and processor",
	website = "https://pipewire.org/",
	git = "https://gitlab.freedesktop.org/pipewire/pipewire",
	-- As Arch Linux: MIT, with the ALSA card profiles, the JACK headers and
	-- other parts LGPL, and the JACK replacement's headers GPL-2.0.
	license = "MIT AND LGPL-2.1-or-later AND GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Wim Taymans and the PipeWire contributors",
		website = "https://pipewire.org/",
	},
	sub_packages = {
		"main",
		"libs",
		"dev",
		"audio",
		"alsa",
		"pulse",
		"jack",
		"jack-client",
		"netjack2",
		"roc",
		"ffado",
		"v4l2",
		"x11-bell",
		"zeroconf",
		"system-services",
		"alsa-card-profiles",
		"gst-plugin",
		"libcamera",
		"onnx",
		"docs",
	},
	main_subs = { "main" },
	sub_bins = {
		main = {
			"pipewire",
			"pw-cli",
			"pw-config",
			"pw-dot",
			"pw-dump",
			"pw-link",
			"pw-metadata",
			"pw-mon",
			"pw-profiler",
			"pw-top",
		},
		libs = {},
		dev = {},
		audio = { "pw-cat", "pw-play", "pw-record", "pw-loopback", "spa-acp-tool", "spa-resample" },
		alsa = {},
		pulse = { "pipewire-pulse" },
		jack = { "pw-jack" },
		["jack-client"] = {},
		netjack2 = {},
		roc = {},
		ffado = {},
		v4l2 = { "pw-v4l2" },
		["x11-bell"] = {},
		zeroconf = {},
		["system-services"] = {},
		["alsa-card-profiles"] = {},
		["gst-plugin"] = {},
		libcamera = {},
		onnx = {},
		docs = {},
	},
	sub_provides = {
		main = {},
		libs = { "libpipewire-0.3.so" },
		dev = {},
		audio = { "ladspa-host", "lv2-host" },
		alsa = {},
		pulse = { "pulse-native-provider" },
		jack = { "jack", "libjack.so", "libjacknet.so", "libjackserver.so" },
		["jack-client"] = {},
		netjack2 = {},
		roc = {},
		ffado = {},
		v4l2 = {},
		["x11-bell"] = {},
		zeroconf = {},
		["system-services"] = {},
		["alsa-card-profiles"] = {},
		["gst-plugin"] = {},
		libcamera = {},
		onnx = {},
		docs = {},
	},
	-- As Arch Linux: PipeWire's JACK and PulseAudio servers replace JACK2
	-- and PulseAudio's daemon; jack-client needs JACK2's libjack.
	sub_conflicts = {
		pulse = { "pulseaudio:main" },
		jack = { "jack2", "pipewire:jack-client" },
		["jack-client"] = { "pipewire:jack" },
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
			commands = { "pipewire", "pw-cli" },
			hints = { dnf = "pipewire", pacman = "pipewire", apt = "pipewire-bin" },
		},
		libs = {
			libs = { "libpipewire-0.3.so.0" },
			hints = { dnf = "pipewire-libs", pacman = "libpipewire", apt = "libpipewire-0.3-0t64" },
		},
		pulse = {
			commands = { "pipewire-pulse" },
			hints = { dnf = "pipewire-pulseaudio", pacman = "pipewire-pulse", apt = "pipewire-pulse" },
		},
	},
	tags = {
		"c",
		"audio",
		"video",
		"multimedia",
		"daemon",
		"sound",
	},
	sources = {
		{
			-- GitLab there may send the archive with another compression, which
			-- fails the hash; Gentoo keeps the original.
			url = {
				"https://gitlab.freedesktop.org/pipewire/pipewire/-/archive/"
					.. version
					.. "/pipewire-"
					.. version
					.. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/62/pipewire-" .. version .. ".tar.bz2",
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
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/bluez:dev",
					"zoi:@core/dbus",
					-- the manual pages and the documentation
					"zoi:@core/doxygen",
					"zoi:@core/fftw:dev",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/jack2:dev",
					"zoi:@core/libcanberra",
					"zoi:@core/libffado:dev",
					"zoi:@core/libselinux",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/libusb",
					"zoi:@core/meson",
					"zoi:@core/ncurses",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/opus:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					-- rst2man, for the manual pages
					"zoi:@core/python/docutils",
					"zoi:@core/readline",
					"zoi:@core/systemd",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@main/avahi:dev",
					"zoi:@main/graphviz",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libebur128:dev",
					"zoi:@main/libfreeaptx:dev",
					"zoi:@main/liblc3:dev",
					"zoi:@main/libldac:dev",
					"zoi:@main/libmysofa:dev",
					"zoi:@main/libcamera",
					"zoi:@main/lilv:dev",
					"zoi:@main/onnxruntime:dev",
					"zoi:@main/roc-toolkit:dev",
					"zoi:@main/sbc:dev",
					"zoi:@main/spandsp:dev",
					"zoi:@main/webrtc-audio-processing-1:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/ncurses",
					"zoi:@core/readline",
					"zoi:@main/pipewire:libs",
				},
				optional = {
					"zoi:@main/pipewire:audio: audio support",
					"zoi:@main/pipewire:pulse: the PulseAudio replacement",
					"zoi:@main/pipewire:jack: the JACK replacement",
					"zoi:@main/rtkit: realtime priority through RealtimeKit",
					"zoi:@main/pipewire:libcamera: cameras through libcamera",
					"zoi:@main/pipewire:onnx: ONNX models in filter chains",
					"zoi:@main/pipewire:roc: ROC network audio streaming",
					"zoi:@main/wireplumber: the session manager",
				},
			},
			libs = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libselinux",
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@main/pipewire:libs",
				},
			},
			audio = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/bluez:libs",
					"zoi:@core/dbus",
					"zoi:@core/fftw:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsndfile",
					"zoi:@core/libusb",
					"zoi:@core/opus",
					"zoi:@core/systemd:libs",
					"zoi:@main/libebur128",
					"zoi:@main/libfreeaptx",
					"zoi:@main/liblc3",
					"zoi:@main/libldac",
					"zoi:@main/libmysofa",
					"zoi:@main/lilv",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:alsa-card-profiles",
					"zoi:@main/pipewire:libs",
					"zoi:@main/sbc",
					"zoi:@main/spandsp",
					"zoi:@main/webrtc-audio-processing-1",
				},
				optional = {
					"zoi:@extra/pipewire-aac: the AAC Bluetooth codec (same PipeWire version)",
				},
			},
			alsa = {
				required = {
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:audio",
					full_build_only("zoi:@main/wireplumber"),
				},
			},
			pulse = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/pulseaudio:libs",
					"zoi:@main/avahi",
					"zoi:@main/dconf",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:audio",
					"zoi:@main/pipewire:libs",
					full_build_only("zoi:@main/wireplumber"),
				},
			},
			jack = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:audio",
					"zoi:@main/pipewire:libs",
					full_build_only("zoi:@main/wireplumber"),
				},
			},
			["jack-client"] = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/jack2",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:audio",
					"zoi:@main/pipewire:libs",
				},
			},
			netjack2 = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/opus",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:audio",
					"zoi:@main/pipewire:libs",
				},
			},
			roc = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:audio",
					"zoi:@main/pipewire:libs",
					"zoi:@main/roc-toolkit",
				},
			},
			ffado = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libffado",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:audio",
					"zoi:@main/pipewire:libs",
				},
			},
			v4l2 = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:libs",
					full_build_only("zoi:@main/wireplumber"),
				},
			},
			["x11-bell"] = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libcanberra",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxfixes",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:audio",
					"zoi:@main/pipewire:libs",
				},
			},
			zeroconf = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/openssl",
					"zoi:@core/opus",
					"zoi:@main/avahi",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:audio",
					"zoi:@main/pipewire:libs",
				},
			},
			["system-services"] = {
				required = {
					"zoi:@core/systemd",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:pulse",
				},
			},
			["alsa-card-profiles"] = {},
			["gst-plugin"] = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:audio",
					"zoi:@main/pipewire:libs",
					full_build_only("zoi:@main/wireplumber"),
				},
			},
			libcamera = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/libcamera",
					"zoi:@main/libcamera:ipa",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:libs",
				},
			},
			onnx = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/onnxruntime",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:audio",
				},
			},
			docs = {},
		},
	},
})

-- Services of the users (in main and pulse); those in system-services are
-- for running it system-wide.
service({
	units = {
		systemd = {
			"pipewire.socket",
			"pipewire.service",
			"pipewire-pulse.socket",
			"pipewire-pulse.service",
		},
	},
})

local src = "pipewire-" .. version
local pw = "usr/lib/pipewire-0.3"
local spa = "usr/lib/spa-0.2"
local man1 = "usr/share/man/man1"
local man5 = "usr/share/man/man5"
local man7 = "usr/share/man/man7"

-- Each sub-package's files, in the order Arch Linux picks them: a
-- sub-package's paths are taken after those of the ones before it, and main
-- keeps what is left.
local order = {
	"alsa-card-profiles",
	"gst-plugin",
	"libcamera",
	"onnx",
	"audio",
	"docs",
	"ffado",
	"jack-client",
	"jack",
	"netjack2",
	"roc",
	"pulse",
	"v4l2",
	"x11-bell",
	"zeroconf",
	"system-services",
	"dev",
	"libs",
}
local picks = {
	["alsa-card-profiles"] = { "usr/lib/udev", "usr/share/alsa-card-profile" },
	["gst-plugin"] = { "usr/lib/gstreamer-1.0" },
	libcamera = { spa .. "/libcamera" },
	onnx = { spa .. "/filter-graph/libspa-filter-graph-plugin-onnx.so" },
	docs = { "usr/share/doc" },
	audio = {
		"usr/bin/pipewire-aes67",
		"usr/bin/pw-cat",
		"usr/bin/pw-loopback",
		"usr/bin/pw-mididump",
		"usr/bin/pw-midi2play",
		"usr/bin/pw-midi2record",
		"usr/bin/pw-sysex",
		"usr/bin/pw-dsdplay",
		"usr/bin/pw-encplay",
		"usr/bin/pw-midiplay",
		"usr/bin/pw-play",
		"usr/bin/pw-midirecord",
		"usr/bin/pw-record",
		"usr/bin/spa-acp-tool",
		"usr/bin/spa-resample",
		pw .. "/libpipewire-module-rtp-sap.so",
		pw .. "/libpipewire-module-rtp-sink.so",
		pw .. "/libpipewire-module-rtp-source.so",
		spa .. "/aec/libspa-aec-webrtc.so",
		spa .. "/alsa",
		spa .. "/bluez5",
		spa .. "/filter-graph",
		"usr/lib/alsa-lib",
		"usr/share/spa-0.2/bluez5",
		"usr/share/alsa",
		man1 .. "/pw-cat.1",
		man1 .. "/pw-loopback.1",
		man1 .. "/pw-mididump.1",
		man1 .. "/spa-acp-tool.1",
		man1 .. "/spa-resample.1",
		man7 .. "/libpipewire-module-rtp-sap.7",
		man7 .. "/libpipewire-module-rtp-sink.7",
		man7 .. "/libpipewire-module-rtp-source.7",
		"usr/share/pipewire/pipewire-aes67.conf",
	},
	ffado = {
		pw .. "/libpipewire-module-ffado*.so",
		man7 .. "/libpipewire-module-ffado-driver.7",
	},
	["jack-client"] = {
		pw .. "/libpipewire-module-jack-tunnel.so",
		pw .. "/libpipewire-module-jackdbus-detect.so",
		spa .. "/jack",
		man7 .. "/libpipewire-module-jack-tunnel.7",
		man7 .. "/libpipewire-module-jackdbus-detect.7",
	},
	jack = {
		"usr/bin/pw-jack",
		"usr/include/jack",
		"usr/lib/libjack*",
		"usr/lib/pkgconfig/jack*.pc",
		man1 .. "/pw-jack.1",
		man5 .. "/pipewire-jack.conf.5",
		"usr/share/pipewire/jack.conf",
	},
	netjack2 = {
		pw .. "/libpipewire-module-netjack2*.so",
		man7 .. "/libpipewire-module-netjack2*.7",
	},
	roc = {
		pw .. "/libpipewire-module-roc*.so",
		man7 .. "/libpipewire-module-roc-*.7",
	},
	pulse = {
		"usr/bin/pipewire-pulse",
		pw .. "/libpipewire-module-protocol-pulse.so",
		pw .. "/libpipewire-module-pulse-tunnel.so",
		"usr/lib/systemd/user/pipewire-pulse.*",
		"usr/share/glib-2.0/schemas/org.freedesktop.pulseaudio.gschema.xml",
		man1 .. "/pipewire-pulse.1",
		man5 .. "/pipewire-pulse.conf.5",
		man7 .. "/libpipewire-module-protocol-pulse.7",
		man7 .. "/libpipewire-module-pulse-tunnel.7",
		man7 .. "/pipewire-pulse*.7",
		"usr/share/pipewire/pipewire-pulse.conf*",
	},
	v4l2 = {
		"usr/bin/pw-v4l2",
		pw .. "/v4l2",
		man1 .. "/pw-v4l2.1",
	},
	["x11-bell"] = {
		pw .. "/libpipewire-module-x11-bell.so",
		man7 .. "/libpipewire-module-x11-bell.7",
	},
	zeroconf = {
		pw .. "/libpipewire-module-rtp-session.so",
		pw .. "/libpipewire-module-snapcast-discover.so",
		pw .. "/libpipewire-module-raop-*.so",
		pw .. "/libpipewire-module-zeroconf-*.so",
		man7 .. "/libpipewire-module-rtp-session.7",
		man7 .. "/libpipewire-module-snapcast-discover.7",
		man7 .. "/libpipewire-module-raop-*.7",
		man7 .. "/libpipewire-module-zeroconf-*.7",
	},
	["system-services"] = { "usr/lib/systemd/system" },
	dev = {
		"usr/include/pipewire-0.3",
		"usr/include/spa-0.2",
		"usr/lib/libpipewire-0.3.so",
		"usr/lib/pkgconfig/libpipewire-0.3.pc",
		"usr/lib/pkgconfig/libspa-0.2.pc",
	},
	libs = {
		pw,
		spa,
		"usr/lib/libpipewire-0.3.so.*",
		man7 .. "/libpipewire*",
	},
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dbluez5-codec-aac=disabled",
			"-Dbluez5-codec-lc3plus=disabled",
			"-Dbluez5-codec-ldac-dec=disabled",
			"-Dbluez5-backend-native-mm=disabled",
			"-Ddocs=enabled",
			"-Dman=enabled",
			"-Dexamples=enabled",
			"-Dtests=enabled",
			"-Dinstalled_tests=disabled",
			"-Djack-devel=true",
			"-Dlibjack-path=/usr/lib",
			"-Dlibcamera=enabled",
			"-Donnxruntime=enabled",
			"-Droc=enabled",
			"-Dsdl2=disabled",
			"-Dffmpeg=disabled",
			"-Dpw-cat-ffmpeg=disabled",
			"-Dvulkan=disabled",
			"-Devl=disabled",
			"-Dtest=disabled",
			"-Dvolume=disabled",
			"-Drlimits-install=false",
			"-Dselinux=enabled",
			"-Dsession-managers=[]",
			"-Dsnap=disabled",
			"-Dsystemd-system-service=enabled",
			"-Dudevrulesdir=/usr/lib/udev/rules.d",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")

	-- As Arch Linux's install scripts: the sockets start with every user's
	-- session.
	sh.run([[
		wants="$ROOT/usr/lib/systemd/user/sockets.target.wants"
		install -dm755 "$wants"
		ln -s ../pipewire.socket "$wants/pipewire.socket"
	]])

	if sub == "alsa" then
		-- As Arch Linux: only the link that makes PipeWire ALSA's default
		-- device, and the marker media sessions look for.
		sh.run([[
			find "$ROOT" -mindepth 1 -maxdepth 1 -exec rm -r {} +
			install -dm755 "$ROOT/etc/alsa/conf.d"
			ln -s /usr/share/alsa/alsa.conf.d/99-pipewire-default.conf "$ROOT/etc/alsa/conf.d/"
			install -Dm644 /dev/null "$ROOT/usr/share/pipewire/media-session.d/with-alsa"
		]])
		zlicense(src .. "/COPYING")
		return
	end

	for _, name in ipairs(order) do
		if name == sub then
			files.keep(picks[name])
			break
		end
		files.remove(picks[name])
	end

	if sub == "main" then
		sh.run([[
			for d in filter-chain minimal pipewire pipewire-avb; do
				install -dm755 "$ROOT/etc/pipewire/$d.conf.d"
			done
		]])
	elseif sub == "libs" then
		sh.run([[
			install -dm755 "$ROOT/etc/pipewire/client.conf.d" "$ROOT/etc/pipewire/client-rt.conf.d"
		]])
	elseif sub == "audio" then
		sh.run([[
			install -dm755 "$ROOT/etc/pipewire/pipewire-aes67.conf.d" "$ROOT/etc/alsa/conf.d"
			ln -s /usr/share/alsa/alsa.conf.d/50-pipewire.conf "$ROOT/etc/alsa/conf.d/"
		]])
	elseif sub == "pulse" then
		sh.run([[
			install -dm755 "$ROOT/etc/pipewire/pipewire-pulse.conf.d"
			install -Dm644 /dev/null "$ROOT/usr/share/pipewire/media-session.d/with-pulseaudio"
			wants="$ROOT/usr/lib/systemd/user/sockets.target.wants"
			install -dm755 "$wants"
			ln -s ../pipewire-pulse.socket "$wants/pipewire-pulse.socket"
		]])
	elseif sub == "jack" then
		sh.run([[
			install -dm755 "$ROOT/etc/pipewire/jack.conf.d"
			install -Dm644 /dev/null "$ROOT/usr/share/pipewire/media-session.d/with-jack"
		]])
	elseif sub == "system-services" then
		-- As Arch Linux: the system daemon's locked user.
		sh.run([[
			install -Dm644 "$PKGLUADIR/files/pipewire-sysusers.conf" "$ROOT/usr/lib/sysusers.d/pipewire.conf"
		]])
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- daemon and tools.
		main = [[
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/pipewire"
			test -L "$ROOT/usr/lib/systemd/user/sockets.target.wants/pipewire.socket"
			test -f "$ROOT/usr/lib/systemd/user/pipewire.service"
			test -f "$ROOT/usr/share/pipewire/pipewire.conf"
			test ! -e "$ROOT/usr/bin/pipewire-pulse"
			test ! -e "$ROOT/usr/lib/libjack.so.0"
			# The library and its plugins are in the libs sub-package.
			LD_LIBRARY_PATH="$PWD/build/src/pipewire" SPA_PLUGIN_DIR="$PWD/build/spa/plugins" \
				"$ROOT/usr/bin/pipewire" --version | grep -q "$VER"
		]],
		libs = [[
			test -e "$ROOT/usr/lib/libpipewire-0.3.so.0"
			test -f "$ROOT/usr/lib/spa-0.2/support/libspa-support.so"
			test -f "$ROOT/usr/lib/pipewire-0.3/libpipewire-module-protocol-native.so"
			test ! -e "$ROOT/usr/lib/spa-0.2/alsa"
		]],
		dev = [[
			test -f "$ROOT/usr/include/pipewire-0.3/pipewire/pipewire.h"
			test -f "$ROOT/usr/include/spa-0.2/spa/utils/defs.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libpipewire-0.3)" = "$VER"
		]],
		audio = [[
			test -f "$ROOT/usr/lib/spa-0.2/alsa/libspa-alsa.so"
			test -f "$ROOT/usr/lib/spa-0.2/bluez5/libspa-bluez5.so"
			test -f "$ROOT/usr/lib/spa-0.2/aec/libspa-aec-webrtc.so"
			test -f "$ROOT/usr/lib/alsa-lib/libasound_module_pcm_pipewire.so"
			test -L "$ROOT/etc/alsa/conf.d/50-pipewire.conf"
			test -x "$ROOT/usr/bin/pw-cat"
		]],
		alsa = [[
			test -L "$ROOT/etc/alsa/conf.d/99-pipewire-default.conf"
		]],
		pulse = [[
			# A link to the daemon, which is in main.
			test "$(readlink "$ROOT/usr/bin/pipewire-pulse")" = pipewire
			test -f "$ROOT/usr/lib/pipewire-0.3/libpipewire-module-protocol-pulse.so"
			test -L "$ROOT/usr/lib/systemd/user/sockets.target.wants/pipewire-pulse.socket"
		]],
		jack = [[
			test -e "$ROOT/usr/lib/libjack.so.0"
			test -f "$ROOT/usr/include/jack/jack.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" jack
		]],
		["jack-client"] = [[
			test -f "$ROOT/usr/lib/spa-0.2/jack/libspa-jack.so"
		]],
		netjack2 = [[
			ls "$ROOT"/usr/lib/pipewire-0.3/libpipewire-module-netjack2-*.so >/dev/null
		]],
		roc = [[
			for m in sink source; do
				readelf -d "$ROOT/usr/lib/pipewire-0.3/libpipewire-module-roc-$m.so" | grep -q 'NEEDED.*libroc'
			done
		]],
		ffado = [[
			test -f "$ROOT/usr/lib/pipewire-0.3/libpipewire-module-ffado-driver.so"
		]],
		v4l2 = [[
			test -f "$ROOT/usr/lib/pipewire-0.3/v4l2/libpw-v4l2.so"
			test -x "$ROOT/usr/bin/pw-v4l2"
		]],
		["x11-bell"] = [[
			test -f "$ROOT/usr/lib/pipewire-0.3/libpipewire-module-x11-bell.so"
		]],
		zeroconf = [[
			ls "$ROOT"/usr/lib/pipewire-0.3/libpipewire-module-zeroconf-*.so >/dev/null
			ls "$ROOT"/usr/lib/pipewire-0.3/libpipewire-module-raop-*.so >/dev/null
		]],
		["system-services"] = [[
			test -f "$ROOT/usr/lib/systemd/system/pipewire.service"
			test -f "$ROOT/usr/lib/sysusers.d/pipewire.conf"
		]],
		["alsa-card-profiles"] = [[
			test -d "$ROOT/usr/share/alsa-card-profile/mixer"
			test -f "$ROOT/usr/lib/udev/rules.d/90-pipewire-alsa.rules"
		]],
		["gst-plugin"] = [[
			test -f "$ROOT/usr/lib/gstreamer-1.0/libgstpipewire.so"
		]],
		libcamera = [[
			test -f "$ROOT/usr/lib/spa-0.2/libcamera/libspa-libcamera.so"
			readelf -d "$ROOT/usr/lib/spa-0.2/libcamera/libspa-libcamera.so" | grep -q 'libcamera'
		]],
		onnx = [[
			f="$ROOT/usr/lib/spa-0.2/filter-graph/libspa-filter-graph-plugin-onnx.so"
			readelf -d "$f" | grep -q 'NEEDED.*libonnxruntime'
		]],
		docs = [[
			test -s "$ROOT/usr/share/doc/pipewire/html/index.html"
			# Graphviz's graphs (and their legend).
			find "$ROOT/usr/share/doc/pipewire/html" -name '*__incl.*' -o -name 'graph_legend*' -o -name '*_dep__incl.*' | grep -q .
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
