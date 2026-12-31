local version = ZOI.VERSION or "1.9.22"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Gentoo's Manifest. Arch Linux
-- builds the signed git tag.
local sha512 =
	"d93cb2bcc57b72b6815eed143de1092d14fe22542ae9a1f8480d9ed5f44b59c50f81279d18bdd84ff6276ddd71ca1aa64a1e46d61199a5eda0d873a356194ab4"

-- The JACK low-latency audio server and its libraries, as Arch Linux builds
-- it: built with Zoidberg's waf instead of the bundled one (which current
-- Python cannot run), Berkeley DB 5.3 for metadata (Arch's patch, patches/),
-- ALSA, Opus netjack2, libsamplerate, systemd, D-Bus and the API
-- documentation, split as Arch's jack2, jack2-dbus and jack2-docs, with the
-- headers in dev, and the FireWire driver (FFADO; libffado optional, as in
-- Arch).
-- jack_control (in dbus) is Python and needs dbus-python, as Arch Linux's
-- jack2-dbus depends.

metadata({
	name = "jack2",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "JACK low-latency audio server and client libraries",
	website = "https://jackaudio.org/",
	git = "https://github.com/jackaudio/jack2",
	-- As Arch Linux: the server GPL, the libraries LGPL.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Grame, Stéphane Letz, falkTX and the JACK developers",
		website = "https://jackaudio.org/",
	},
	-- main: jackd, libjack, libjackserver, libjacknet and the drivers
	-- dbus: jackdbus, jack_control and the D-Bus service
	-- dev: the headers, .so links and pkg-config file
	-- docs: the API documentation
	sub_packages = { "main", "dbus", "dev", "docs" },
	-- docs was called doc before.
	sub_replaces = {
		docs = { "@core/jack2:doc" },
	},
	main_subs = { "main" },
	sub_bins = {
		main = { "jackd" },
		dbus = { "jack_control", "jackdbus" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libjack.so", "libjacknet.so", "libjackserver.so" },
		dbus = {},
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
			libs = { "libjack.so.0" },
			commands = { "jackd" },
			hints = { dnf = "jack-audio-connection-kit", pacman = "jack2", apt = "jackd2" },
		},
	},
	tags = {
		"c++",
		"library",
		"audio",
		"sound",
		"realtime",
	},
	sources = {
		{
			url = "https://github.com/jackaudio/jack2/archive/v" .. version .. "/jack2-" .. version .. ".tar.gz",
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
					"zoi:@core/db5.3",
					"zoi:@core/dbus",
					"zoi:@core/doxygen",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/libffado:dev",
					"zoi:@core/libsamplerate:dev",
					"zoi:@core/opus:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/waf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/db5.3",
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libsamplerate",
					"zoi:@core/opus",
					"zoi:@core/systemd:libs",
				},
				-- jack_firewire.so, loaded only for the firewire backend
				optional = {
					"zoi:@core/libffado: FireWire audio interfaces (the firewire driver)",
				},
			},
			dbus = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/expat",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/jack2",
					"zoi:@core/python",
					"zoi:@main/python/dbus-python",
				},
			},
			dev = {
				required = {
					"zoi:@core/jack2",
				},
			},
			docs = {},
		},
	},
})

local src = "jack2-" .. version

function prepare()
	once.run("prepared", function()
		-- Arch Linux's patch: Berkeley DB 5.3's header and library names.
		sh.run([[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- As Arch Linux: Zoidberg's waf, with jack2's own waf tools
		-- (autooptions) on PYTHONPATH, and Berkeley DB 5.3.
		sh.run(
			[[
			cd "$SRC"
			rm -r waflib
			export CXXFLAGS="${CXXFLAGS:-} -I/usr/include/db5.3"
			export LDFLAGS="${LDFLAGS:-} -ldb-5.3"
			export LINKFLAGS="$LDFLAGS"
			export PYTHONPATH="$PWD${PYTHONPATH:+:$PYTHONPATH}"
			waf configure --prefix=/usr --htmldir=/usr/share/doc/jack2/html --autostart=none \
				--doxygen=yes --systemd-unit --classic --dbus --firewire=yes
			waf build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	sh.run([[cd "$SRC" && PYTHONPATH="$PWD" waf install --destdir="$ROOT"]], { SRC = src })
	if sub == "dbus" then
		files.keep({ "usr/bin/jackdbus", "usr/bin/jack_control", "usr/share/dbus-1" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libjack*.so", "usr/lib/pkgconfig" })
	elseif sub == "docs" then
		files.keep({ "usr/share/doc/jack2" })
	elseif sub == "main" then
		files.remove({ "usr/bin/jackdbus", "usr/bin/jack_control", "usr/share/dbus-1", "usr/include", "usr/lib/libjack*.so", "usr/lib/pkgconfig", "usr/share/doc/jack2" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/jackd" --version | grep -F "$VER"
			readelf -d "$ROOT/usr/lib/jack/jack_firewire.so" | grep -q 'NEEDED.*libffado'
		]],
		dev = [[
			test -f "$ROOT/usr/include/jack/jack.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" jack
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
