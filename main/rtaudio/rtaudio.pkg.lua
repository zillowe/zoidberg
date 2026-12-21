local version = ZOI.VERSION or "6.0.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux downloads it; the
-- hash matches Arch Linux's PKGBUILD and Gentoo's Manifest (SHA512).
-- Upstream signs nothing.
local sha512 =
	"085feb2673185460717ba45fc87254961e477823759e11281092c1ba13301303de1cd36aa9efeba0710cbf2c70f2e2f7f9e41173cf372ded528c41612b19acd5"

-- RtAudio, a C++ (and C) API for realtime audio input and output, as Arch
-- Linux builds it: Meson, the ALSA, JACK and PulseAudio backends (the
-- macOS and Windows ones off), and the Doxygen API reference. MLT's
-- rtaudio consumer (@main/mlt) plays through it. Upstream's tests run in
-- test() (they enumerate devices without opening any).
--   main: librtaudio
--   dev:  the headers, .so link and pkg-config file
--   docs: the HTML API reference (Arch Linux's rtaudio-docs)

metadata({
	name = "rtaudio",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A set of C++ classes that provide a common API for realtime audio input/output",
	website = "https://www.music.mcgill.ca/~gary/rtaudio/",
	git = "https://github.com/thestk/rtaudio",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gary P. Scavone and the RtAudio contributors",
		website = "https://www.music.mcgill.ca/~gary/rtaudio/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "librtaudio.so" },
		dev = {},
		docs = {},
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
			libs = { "librtaudio.so.7" },
			hints = { dnf = "rtaudio", pacman = "rtaudio", apt = "librtaudio7" },
		},
	},
	tags = { "c++", "library", "audio", "alsa", "jack", "pulseaudio" },
	sources = {
		{
			url = "https://github.com/thestk/rtaudio/archive/" .. version .. "/rtaudio-" .. version .. ".tar.gz",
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
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/jack2:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/jack2",
					"zoi:@core/pulseaudio:libs",
				},
			},
			dev = {
				required = {
					"zoi:@main/rtaudio",
				},
			},
		},
	},
})

local src = "rtaudio-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/librtaudio.so",
	"usr/lib/pkgconfig",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dalsa=enabled",
			"-Djack=enabled",
			"-Dpulse=enabled",
			"-Dcore=disabled",
			"-Ddsound=disabled",
			"-Dasio=disabled",
			"-Dwasapi=disabled",
			"-Ddocs=true",
			"-Dinstall_docs=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/librtaudio.so.7"
			for lib in libasound libjack libpulse-simple; do
				readelf -d "$ROOT/usr/lib/librtaudio.so.7" | grep -q "$lib"
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/rtaudio/RtAudio.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion rtaudio)" = "$VER"
		]],
		docs = [[
			find "$ROOT/usr/share/doc" -name index.html | grep -q .
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
