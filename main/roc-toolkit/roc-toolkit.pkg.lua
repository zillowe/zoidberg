local version = ZOI.VERSION or "0.4.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Arch Linux's sha512sums,
-- Alpine Linux's APKBUILD and Fedora's sources file. Upstream signs
-- nothing.
local sha512 =
	"51763287ee825b6617273ededd9e77560f4223b8ba4a577855c3225908e848895a4f925163862cf6d19a8215245ec26f33d07d6cb80c51768d37eaa06ac02063"

-- Roc, real-time audio streaming over the network, as Arch Linux builds it
-- (SCons): the system OpenFEC, SpeexDSP, libunwind and libuv, the
-- ALSA and PulseAudio backends, the command-line tools (option parsers
-- from gengetopt, address parsers from ragel) and upstream's tests
-- (CppUTest). Difference: SoX is not packaged, so its backend is off
-- (--disable-sox, as Alpine Linux) and the tools read and write files
-- through libsndfile instead (as Alpine Linux). OpenSSL is off: this version
-- does not use it yet. PipeWire's ROC modules
-- (libpipewire-module-roc-sink/-source) link it.
--   main: libroc.so.0.4 and roc-copy, roc-recv, roc-send
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "roc-toolkit",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Real-time audio streaming over the network",
	website = "https://roc-streaming.org/",
	git = "https://github.com/roc-streaming/roc-toolkit",
	license = "MPL-2.0 AND CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Roc Streaming authors",
		website = "https://roc-streaming.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "roc-copy", "roc-recv", "roc-send" },
		dev = {},
	},
	sub_provides = {
		main = { "libroc.so" },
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
			libs = { "libroc.so.0.4" },
			hints = { dnf = "roc-toolkit", pacman = "roc-toolkit" },
		},
	},
	tags = { "c++", "library", "audio", "network", "streaming" },
	sources = {
		{
			url = "https://github.com/roc-streaming/roc-toolkit/archive/v"
				.. version
				.. "/roc-toolkit-v"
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
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/gcc",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/libunwind",
					"zoi:@core/libuv",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/scons",
					"zoi:@core/speexdsp:dev",
					"zoi:@main/cpputest",
					"zoi:@main/gengetopt",
					"zoi:@main/openfec:dev",
					"zoi:@main/ragel",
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
					"zoi:@core/libsndfile",
					"zoi:@core/libunwind",
					"zoi:@core/libuv",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/speexdsp",
					"zoi:@main/openfec",
				},
			},
			dev = {
				required = {
					"zoi:@main/roc-toolkit",
					-- Its .pc files require these.
					"zoi:@core/speexdsp:dev",
					"zoi:@main/openfec:dev",
				},
			},
		},
	},
})

local src = "roc-toolkit-" .. version
local dev_files = { "usr/include", "usr/lib/libroc.so", "usr/lib/pkgconfig" }
local scons_opts = "--prefix=/usr --libdir=/usr/lib --disable-sox --disable-openssl"

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && scons -j"$(nproc)" ]] .. scons_opts .. [[ --enable-tests --enable-examples]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[cd "$SRC" && DESTDIR="$ROOT/" scons ]] .. scons_opts .. [[ install]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/3rdparty/hedley/COPYING", "hedley.COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library's backends and tools.
		main = [[
			(cd "$SRC" && scons -j"$(nproc)" ]] .. scons_opts .. [[ --enable-tests --enable-examples test)
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			lib="$(ls "$ROOT"/usr/lib/libroc.so.0.* | head -n1)"
			for n in libopenfec libspeexdsp libuv; do
				readelf -d "$lib" | grep "NEEDED.*$n"
			done
			"$ROOT/usr/bin/roc-send" --version | grep -q "$VER"
			"$ROOT/usr/bin/roc-recv" --help >/dev/null
			readelf -d "$ROOT/usr/bin/roc-copy" | grep -q 'NEEDED.*libsndfile'
		]],
		dev = [[
			test -f "$ROOT/usr/include/roc/receiver.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion roc)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
