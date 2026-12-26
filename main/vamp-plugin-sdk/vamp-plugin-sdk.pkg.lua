local version = ZOI.VERSION or "2.10"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Arch Linux's sha512sums and
-- Fedora's sources file. Upstream signs nothing.
local sha512 =
	"67a71e5396eab5ce9503e9111b4cfc16fc9755cf6ae2d8dfc99ed29fd91e75eaf0de9a9c55ce8f7751f04c235eb86430856eff18f02adde54f1850a87c917ef0"

-- The Vamp audio analysis plugin SDK, as Arch Linux builds it: the plugin
-- and host libraries, the example plugins, vamp-simple-host (with
-- libsndfile) and vamp-rdf-template-generator; the static libraries are
-- dropped, as Arch Linux's makepkg does. core/rubberband builds its Vamp
-- plugin with it.
--   main: libvamp-sdk.so.2, libvamp-hostsdk.so.3, the example plugins and
--         the programs
--   dev:  the headers, .so links and pkg-config files

metadata({
	name = "vamp-plugin-sdk",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The Vamp audio analysis plug-in system",
	website = "https://www.vamp-plugins.org/",
	git = "https://github.com/vamp-plugins/vamp-plugin-sdk",
	license = "BSD-3-Clause AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Chris Cannam and the Centre for Digital Music, Queen Mary University of London",
		website = "https://www.vamp-plugins.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "vamp-simple-host", "vamp-rdf-template-generator" },
		dev = {},
	},
	sub_provides = {
		main = { "libvamp-sdk.so", "libvamp-hostsdk.so" },
		dev = {},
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
			libs = { "libvamp-sdk.so.2", "libvamp-hostsdk.so.3" },
			hints = { dnf = "vamp-plugin-sdk", pacman = "vamp-plugin-sdk", apt = "libvamp-sdk2v5" },
		},
	},
	tags = { "c++", "library", "audio", "plugin" },
	sources = {
		{
			url = "https://github.com/vamp-plugins/vamp-plugin-sdk/archive/refs/tags/vamp-plugin-sdk-v"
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
					"zoi:@core/gcc",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libsndfile",
				},
			},
			dev = {
				required = {
					"zoi:@main/vamp-plugin-sdk",
				},
			},
		},
	},
})

local src = "vamp-plugin-sdk-vamp-plugin-sdk-v" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libvamp-sdk.so",
	"usr/lib/libvamp-hostsdk.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, {})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.a "$ROOT"/usr/lib/*.la]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream has no test suite: the staged host lists the staged
		-- example plugins and runs one on a generated WAV file.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib" VAMP_PATH="$ROOT/usr/lib/vamp"
			host="$ROOT/usr/bin/vamp-simple-host"
			"$host" --list-ids | grep -q 'vamp-example-plugins:percussiononsets'
			python3 - <<'EOF2'
import math, struct, wave
with wave.open("t.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(44100)
    w.writeframes(b"".join(struct.pack("<h", int(9000 * math.sin(i / 7))) for i in range(44100)))
EOF2
			"$host" vamp-example-plugins:powerspectrum t.wav >/dev/null
			rm t.wav
		]],
		dev = [[
			test -f "$ROOT/usr/include/vamp-sdk/Plugin.h"
			test -f "$ROOT/usr/include/vamp-hostsdk/PluginLoader.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion vamp-sdk)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
