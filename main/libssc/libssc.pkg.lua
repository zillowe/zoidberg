local version = ZOI.VERSION or "0.4.4"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Codeberg's archive of the tag; the hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds the git tag; upstream signs nothing.
local sha512 =
	"9240970f6a70f4900ef2d8fad337dac815ea2602b3b395943326fb086f59d24dcf59b76bdbc6014ebd3c450eaad5393465ca038c165845ffe99bf8e282a5c170"

-- libssc, which exposes the sensors of the Qualcomm Sensor Core (SSC, on
-- Snapdragon phones and laptops) over QMI and QRTR, as Arch Linux builds
-- it: the library (its protocol code generated with protoc-c), the ssccli
-- tool, introspection data and the Vala API, with upstream's tests (run
-- against its mock SSC server, as Alpine Linux does). @main/iio-sensor-proxy
-- reads proximity, light, accelerometer and compass sensors through it.
--   main: libssc.so.2, ssccli and the typelib
--   dev:  the headers, libssc.so, the pkg-config file, GIR and vapi

metadata({
	name = "libssc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for exposing Qualcomm Sensor Core sensors to Linux",
	website = "https://libssc.dylanvanassche.be/",
	git = "https://codeberg.org/DylanVanAssche/libssc",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dylan Van Assche",
		website = "https://codeberg.org/DylanVanAssche",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ssccli" },
		dev = {},
	},
	sub_provides = {
		main = { "libssc.so" },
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
			libs = { "libssc.so.2" },
			hints = { pacman = "libssc" },
		},
	},
	tags = { "c", "library", "sensors", "qualcomm", "hardware" },
	sources = {
		{
			url = "https://codeberg.org/DylanVanAssche/libssc/archive/v" .. version .. ".tar.gz",
			name = "libssc-" .. version .. ".tar.gz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libqmi",
					"zoi:@core/libqrtr-glib",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					-- protoc and protoc-gen-c generate the protocol code.
					"zoi:@main/protobuf",
					"zoi:@main/protobuf-c:compiler",
					"zoi:@main/protobuf-c:dev",
					-- The mock server of the tests.
					"zoi:@core/python",
					"zoi:@main/python/protobuf",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libqmi",
					"zoi:@core/libqrtr-glib",
					"zoi:@main/protobuf-c",
				},
			},
			dev = {
				required = {
					"zoi:@core/libqmi",
					"zoi:@main/libssc",
				},
			},
		},
	},
})

-- Codeberg's archive unpacks to the bare repository name.
local src = "libssc"
local dev_files = {
	"usr/include",
	"usr/lib/libssc.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	-- Upstream's installed tests and mock server (with its Python module,
	-- ssc_server) are for its own CI.
	sh.run([[rm -r "$ROOT/usr/lib/installed-tests" "$ROOT"/usr/lib/python*]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests against the mock SSC server (as Alpine Linux;
		-- skipped on a kernel without QRTR sockets), then the staged library
		-- and tool.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libssc.so.2"
			readelf -d "$ROOT/usr/lib/libssc.so.2" | grep -q 'libqmi-glib'
			readelf -d "$ROOT/usr/lib/libssc.so.2" | grep -q 'libprotobuf-c'
			test -x "$ROOT/usr/bin/ssccli"
			test -s "$ROOT/usr/lib/girepository-1.0/SSC-2.typelib"
		]],
		dev = [[
			test -d "$ROOT/usr/include/libssc"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libssc)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
