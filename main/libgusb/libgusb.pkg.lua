local version = ZOI.VERSION or "0.4.9"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Fedora's
-- sources file (sha512). Upstream signs nothing for it (Arch Linux builds the
-- git tag).
local sha512 =
	"61052b02ae826cdd24fd1ed8938ce893b37176aae839d789f56c2f37822c8b8f965ca0049cbdffc021eb379e46fc894d3621b46a7585719bde27d908137e4a27"

-- GObject wrapper for libusb (colord, fwupd), as Arch Linux builds it:
-- GObject introspection data, the Vala API, the gi-docgen reference and
-- upstream's tests with umockdev. Split as Arch Linux, with the headers apart:
--   main: libgusb.so.2, its typelib and gusbcmd
--   dev:  its headers, libgusb.so, pkg-config file, GIR and Vala API
--   docs: the API reference (Arch's libgusb-docs)

metadata({
	name = "libgusb",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GObject wrapper for libusb",
	website = "https://github.com/hughsie/libgusb",
	git = "https://github.com/hughsie/libgusb",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes and the libgusb contributors",
		website = "https://github.com/hughsie/libgusb",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgusb.so" },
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
			libs = { "libgusb.so.2" },
			hints = { dnf = "libgusb", pacman = "libgusb", apt = "libgusb2" },
		},
	},
	tags = { "c", "library", "usb", "glib" },
	sources = {
		{
			url = "https://github.com/hughsie/libgusb/releases/download/" .. version .. "/libgusb-" .. version .. ".tar.xz",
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
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libusb",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/packaging",
					-- upstream's tests
					"zoi:@core/umockdev:dev",
					"zoi:@core/vala",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-glib",
					"zoi:@core/libusb",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libusb",
					"zoi:@main/libgusb",
				},
			},
			docs = {},
		},
	},
})

local src = "libgusb-" .. version
local dev_files = { "usr/include", "usr/lib/libgusb.so", "usr/lib/pkgconfig", "usr/share/gir-1.0", "usr/share/vala" }
local docs_files = { "usr/share/doc" }

function prepare()
	once.run("prepared", function()
		-- setuptools has no pkg_resources any more; as upstream since 0.4.9.
		sh.run(
			[[
			f="$SRC/contrib/generate-version-script.py"
			sed -i 's/^from pkg_resources import parse_version$/from packaging.version import parse as parse_version/' "$f"
			grep -q '^from packaging' "$f"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddocs=true",
			"-Dintrospection=true",
			"-Dvapi=true",
			"-Dumockdev=enabled",
			"-Dtests=true",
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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then the staged library.
		-- Of gusb-self-test only the case that emulates a device: the others
		-- want a real one, or do nothing without it.
		main = [[
			meson test -C build --print-errorlogs gusb-exported-api gusb-umockdev-test
			"$(find "$PWD/build" -name gusb-self-test -type f)" -p '/gusb/device[json]'
			test -e "$ROOT/usr/lib/libgusb.so.2"
			readelf -d "$ROOT/usr/lib/libgusb.so.2" | grep -q 'libusb-1.0'
			test -s "$ROOT/usr/lib/girepository-1.0/GUsb-1.0.typelib"
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" gusb
			test -s "$ROOT/usr/share/gir-1.0/GUsb-1.0.gir"
			test -f "$ROOT/usr/share/vala/vapi/gusb.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
