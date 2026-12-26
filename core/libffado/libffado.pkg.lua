local version = ZOI.VERSION or "2.5.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's PKGBUILD
-- (sha512). Upstream publishes no signature.
local sha512 =
	"0c2e21e1ac13111c8090e97cf56ba82e977463e3e0465b603899922aebcefb5144e3779d23f874be1dc269104bb631ad4edd198a13a65bb1e3d2ed3e52bee4c1"

-- FFADO, the driver library for FireWire audio interfaces that JACK's
-- firewire backend uses, built with SCons as Arch Linux builds it (its
-- environment's flags, no debug build, udev rules in /usr/lib/udev), split
-- into main and dev, with the D-Bus control server (ffado-dbus-server,
-- @main/dbus-c++) and ffado-mixer, the PyQt5 mixer that talks to it, as
-- Arch Linux. Unlike Arch: device caches are serialized with expat instead
-- of libxml++ (and glibmm), which Zoidberg does not have.

-- First build: while true, the build goes without @main/python/pyqt5
-- (ffado-mixer is not built, BUILD_MIXER=false): PyQt5 needs this
-- package through its dependencies (Qt 5), a cycle among packages never
-- published before.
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
	name = "libffado",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Driver library for FireWire audio devices",
	website = "https://www.ffado.org/",
	git = "https://subversion.ffado.org/ffado",
	license = "GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pieter Palmers, Jonathan Woithe and the FFADO developers",
		website = "https://www.ffado.org/",
	},
	-- main: libffado.so.2, the ffado-* tools, the device configuration
	--       and the udev rules
	-- dev: its header, libffado.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"ffado-dbus-server",
			"ffado-diag",
			"ffado-test",
			full_build_only("ffado-mixer"),
		},
		dev = {},
	},
	sub_provides = {
		main = { "libffado.so" },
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
			libs = { "libffado.so.2" },
			hints = { dnf = "libffado", pacman = "libffado", apt = "libffado2" },
		},
	},
	tags = { "c++", "library", "audio", "firewire", "driver" },
	sources = {
		{
			url = "https://www.ffado.org/files/libffado-" .. version .. ".tgz",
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
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/libconfig:dev",
					"zoi:@core/libiec61883:dev",
					"zoi:@core/libraw1394:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- the build imports distutils, gone from Python 3.12
					"zoi:@core/python/setuptools",
					"zoi:@core/scons",
					-- the D-Bus server and ffado-mixer
					"zoi:@core/dbus",
					"zoi:@main/dbus-c++:dev",
					"zoi:@main/python/dbus-python",
					full_build_only("zoi:@main/python/pyqt5"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libconfig",
					"zoi:@core/libiec61883",
					"zoi:@core/libraw1394",
					-- ffado-diag and the other Python tools
					"zoi:@core/python",
					-- ffado-dbus-server; ffado-mixer talks to it
					"zoi:@core/dbus",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/dbus-c++",
					"zoi:@main/python/dbus-python",
				},
				-- As Arch Linux.
				optional = {
					"zoi:@main/python/pyqt5: ffado-mixer",
				},
			},
			dev = {
				required = {
					"zoi:@core/libffado",
				},
			},
		},
	},
})

local src = "libffado-" .. version

-- Arch Linux's SCons options, with expat serialization.
local scons_opts = [[
	site="$(python -c 'import site; print(site.getsitepackages()[0])')"
	set -- \
		CUSTOM_ENV=True \
		DEBUG=no \
		MANDIR=/usr/share/man \
		PREFIX=/usr \
		PYPKGDIR="$site" \
		PYTHON_INTERPRETER=/usr/bin/python \
		UDEVDIR=/usr/lib/udev/rules.d \
		SERIALIZE_USE_EXPAT=True \
		BUILD_MIXER=]] .. (first_build and "false" or "true") .. [[

]]

function build()
	once.run("built", function()
		sh.run(
			scons_opts .. [[
			cd "$SRC"
			# Only src/ gets the define; the D-Bus server's sources include
			# the same header and would look for libxml++.
			sed -i "s/^    env\['SERIALIZE_USE_EXPAT'\]=1$/&\n    env.MergeFlags( '-DSERIALIZE_USE_EXPAT' )/" SConstruct
			grep -q "^    env.MergeFlags( '-DSERIALIZE_USE_EXPAT' )" SConstruct
			scons -j"$(nproc)" "$@"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		scons_opts .. [[
		cd "$SRC"
		scons "$@" DESTDIR="$ROOT" install
		install -Dm644 AUTHORS README -t "$ROOT/usr/share/doc/libffado/"
	]],
		{ SRC = src }
	)
	local dev = { "usr/include", "usr/lib/libffado.so", "usr/lib/pkgconfig" }
	if sub == "main" then
		files.remove(dev)
	elseif sub == "dev" then
		files.keep(dev)
	end

	zlicense(src .. "/LICENSE.GPLv2")
	zlicense(src .. "/LICENSE.GPLv3")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Talking to a device needs a FireWire controller and an interface.
	if sub == "main" then
		sh.run(
			[[
			test -e "$ROOT/usr/lib/libffado.so.2"
			readelf -d "$ROOT/usr/lib/libffado.so.2" | grep -q libexpat
			readelf -d "$ROOT/usr/lib/libffado.so.2" | grep -q libiec61883
			ls "$ROOT"/usr/lib/udev/rules.d/*ffado*.rules >/dev/null
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/ffado-test" --help >/dev/null
			readelf -d "$ROOT/usr/bin/ffado-dbus-server" | grep -q 'libdbus-c++-1'
			if [ "$FIRST_BUILD" = 0 ]; then
				test -x "$ROOT/usr/bin/ffado-mixer"
				site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
				test -f "$site/ffado/ffadowindow.py"
			fi
		]],
			{ FIRST_BUILD = first_build and "1" or "0" }
		)
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/libffado/ffado.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libffado
		]])
	end
	return true
end
