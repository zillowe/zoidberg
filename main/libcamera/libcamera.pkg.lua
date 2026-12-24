local version = ZOI.VERSION or "0.8.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the v0.8.0 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux (still on 0.7.2) builds the git tag.
-- Upstream signs its tags only.
local sha512 =
	"21ada092a1944c3476e0a254fe82d2775d2eb833d931dd051bd551a9f12ae596b3cd57f3792335d4ad86479e2247d23056d30e2631aa620897d067002c88e060"

-- As Arch Linux builds it: the camera stack with every pipeline handler and
-- IPA module for the architecture (on arm64 without the Raspberry Pi 5
-- PiSP ones, which need libpisp, not packaged), the GPU software ISP, the
-- V4L2 compatibility layer, udev hotplug, libunwind and libdw backtraces,
-- the GStreamer element, the Python bindings (pybind11), and the cam, qcam
-- and lc-compliance tools; without tracing (LTTng) and the documentation
-- (it needs sphinx-book-theme, doxylink and TeX Live, not packaged).
-- libyuv (@main/libyuv) serves the virtual pipeline handler. The IPA
-- modules are signed with the key generated at build time, after they are
-- stripped (as Arch Linux does by hand), so libcamera loads them in
-- process. Split as Arch Linux:
--   main:       libcamera and libcamera-base, the headers and pkg-config
--               files [libcamera]
--   ipa:        the IPA modules, their proxies and tuning files, and the
--               V4L2 compatibility layer [libcamera-ipa]
--   tools:      cam, qcam, lc-compliance and libcamera-bug-report
--               [libcamera-tools]
--   gst-plugin: the GStreamer source element [gst-plugin-libcamera]
--   python:     the Python bindings [python-libcamera]

metadata({
	name = "libcamera",
	repo = "main",
	version = version,
	revision = "1",
	-- The IPA modules are stripped and signed in package(): stripping
	-- them afterwards would void their signatures.
	debug = { sub_package = true, exclude = { "usr/lib/libcamera/**" } },
	description = "Complex camera support library for Linux, Android and ChromeOS",
	website = "https://libcamera.org/",
	git = "https://gitlab.freedesktop.org/camera/libcamera",
	-- As Arch Linux (the library; the tools, IPA modules and bindings add
	-- GPL-2.0-or-later and BSD-2-Clause parts).
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later AND Apache-2.0 AND BSD-2-Clause AND CC0-1.0 AND (GPL-2.0-or-later WITH Linux-syscall-note OR BSD-3-Clause) AND (GPL-2.0-or-later WITH Linux-syscall-note OR MIT)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libcamera contributors",
		website = "https://libcamera.org/",
	},
	sub_packages = { "main", "ipa", "tools", "gst-plugin", "python" },
	-- ipa needs main, so what uses cameras asks for both.
	main_subs = { "main", "ipa" },
	sub_bins = {
		main = { "libcamera-v4l2" },
		ipa = {},
		tools = { "cam", "qcam", "lc-compliance", "libcamera-bug-report" },
		["gst-plugin"] = {},
		python = {},
	},
	sub_provides = {
		main = { "libcamera.so", "libcamera-base.so" },
		ipa = {},
		tools = {},
		["gst-plugin"] = {},
		python = {},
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
			libs = { "libcamera.so.0.8", "libcamera-base.so.0.8" },
			hints = { dnf = "libcamera", pacman = "libcamera", apt = "libcamera0.8" },
		},
		tools = {
			commands = { "cam" },
			hints = { dnf = "libcamera-tools", pacman = "libcamera-tools", apt = "libcamera-tools" },
		},
		["gst-plugin"] = {
			hints = { dnf = "gstreamer1-plugin-libcamera", pacman = "gst-plugin-libcamera", apt = "gstreamer1.0-libcamera" },
		},
	},
	tags = { "c++", "library", "camera", "video", "multimedia" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/camera/libcamera/-/archive/v"
				.. version
				.. "/libcamera-v"
				.. version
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
					"zoi:@core/elfutils",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnutls",
					"zoi:@core/gtest:dev",
					"zoi:@core/libdrm",
					"zoi:@core/libevent",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libunwind",
					"zoi:@core/libyaml",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					-- signs the IPA modules (src/ipa/ipa-sign.sh)
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/jinja2",
					"zoi:@core/python/ply",
					"zoi:@core/python/pyyaml",
					"zoi:@core/sdl2-compat:dev",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/libyuv",
					"zoi:@main/mesa",
					"zoi:@main/python/pybind11",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/libunwind",
					"zoi:@core/libyaml",
					"zoi:@core/systemd:libs",
					"zoi:@main/libglvnd",
					"zoi:@main/libyuv",
				},
				optional = {
					"zoi:@main/libcamera:gst-plugin: the GStreamer element",
					"zoi:@main/libcamera:tools: cam, qcam and lc-compliance",
				},
			},
			ipa = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/libcamera",
				},
			},
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/gtest",
					"zoi:@core/libdrm",
					"zoi:@core/libevent",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtiff",
					"zoi:@core/libyaml",
					"zoi:@core/sdl2-compat",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/libcamera",
					"zoi:@main/libcamera:ipa",
				},
			},
			["gst-plugin"] = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/libcamera",
					"zoi:@main/libcamera:ipa",
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/libcamera",
					"zoi:@main/libcamera:ipa",
				},
			},
		},
	},
})

local src = "libcamera-v" .. version

-- Each sub-package's files, as Arch Linux picks them (ipa takes all of
-- /usr/lib/libcamera: the modules, their proxies and the V4L2
-- compatibility layer); main keeps what is left.
local picks = {
	ipa = { "usr/lib/libcamera", "usr/share/libcamera" },
	tools = { "usr/bin/cam", "usr/bin/libcamera-bug-report", "usr/bin/lc-compliance", "usr/bin/qcam" },
	["gst-plugin"] = { "usr/lib/gstreamer-1.0" },
	python = { "usr/lib/python3*" },
}
local order = { "ipa", "tools", "gst-plugin", "python" }

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the version for utils/gen-version.sh, as the
		-- archive has no git metadata.
		sh.run([[printf '%s\n' "$VER" > "$SRC/.tarball-version"]], { SRC = src, VER = version })
	end)
end

function build()
	once.run("built", function()
		local flags = {
			"-Dv4l2=enabled",
			"-Dtracing=disabled",
			"-Dtest=true",
			"-Ddocumentation=disabled",
			"-Dandroid=disabled",
			-- needs TensorFlow Lite
			"-Drpi-awb-nn=disabled",
		}
		if SYSTEM.ARCH == "arm64" then
			-- Every Arm pipeline handler and IPA but the Raspberry Pi 5's
			-- PiSP (libpisp is not packaged).
			table.insert(flags, "-Dpipelines=imx8-isi,mali-c55,rkisp1,rpi/vc4,simple,uvcvideo,vimc,virtual")
			table.insert(flags, "-Dipas=mali-c55,rkisp1,rpi/vc4,softisp,vimc")
		end
		meson.setup(src, "build", flags)
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	meson.install("build")
	for _, name in ipairs(order) do
		if name == sub then
			files.keep(picks[name])
			break
		end
		files.remove(picks[name])
	end
	if sub == "ipa" then
		-- As Arch Linux: strip the modules and their proxies, then sign the
		-- modules with the build's private key.
		sh.run(
			[[
			find "$ROOT/usr/lib/libcamera" -type f \( -name '*.so' -o -name '*proxy' \) -exec strip --strip-unneeded {} +
			key="$(find build -type f -iname '*ipa-priv-key.pem' | head -1)"
			for lib in "$ROOT"/usr/lib/libcamera/ipa/*.so; do
				"$SRC/src/ipa/ipa-sign.sh" "$key" "$lib" "$lib.sign"
			done
		]],
			{ SRC = src }
		)
	end
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/BSD-2-Clause.txt")
	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/MIT.txt")
	zlicense(src .. "/LICENSES/Linux-syscall-note.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, without those that need user and network
		-- namespaces (as Arch Linux's check()).
		main = [[
			tests="$(meson test -C build --list | awk '{print $3}' \
				| grep -v -e single_stream_test -e multi_stream_test -e memory_lifetime_test)"
			meson test -C build --print-errorlogs $tests
			test -e "$ROOT/usr/lib/libcamera.so.0.8"
			test ! -e "$ROOT/usr/lib/libcamera"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libcamera)" = "$VER"
		]],
		ipa = [[
			ls "$ROOT"/usr/lib/libcamera/ipa/ipa_*.so >/dev/null
			test -f "$ROOT/usr/lib/libcamera/v4l2-compat.so"
			for lib in "$ROOT"/usr/lib/libcamera/ipa/*.so; do test -s "$lib.sign"; done
		]],
		tools = [[
			for t in cam qcam lc-compliance libcamera-bug-report; do test -x "$ROOT/usr/bin/$t"; done
		]],
		["gst-plugin"] = [[
			test -f "$ROOT/usr/lib/gstreamer-1.0/libgstlibcamera.so"
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			ls "$site"/libcamera/_libcamera*.so >/dev/null
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
