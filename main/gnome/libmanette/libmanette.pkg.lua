local version = ZOI.VERSION or "0.2.13"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"ba7b3a7b15d26b720f4f55241f0a5d9b1c37ab9c7205428da74264ba3f6b7b6f4a8d1c087a61b6e4f8469fa1437d2475bca87ca987bc73d64da144a27652ff6e"
local series = version:match("^(%d+%.%d+)")

-- A GObject game controller library (WebKitGTK's Gamepad API, GNOME Games,
-- Highscore), built as Arch Linux's libmanette: evdev and HID (hidapi)
-- backends with the Steam Deck driver, udev device discovery (libgudev),
-- the manette-test demo, introspection data, the Vala API and the API
-- reference (gi-docgen); upstream's tests run in test() as Arch runs them.
-- Split into main (the library, typelib and manette-test), dev (headers,
-- .so link, pkg-config file, GIR and vapi) and docs (Arch's
-- libmanette-docs).

metadata({
	name = "libmanette",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple GObject game controller library",
	website = "https://gnome.pages.gitlab.gnome.org/libmanette/",
	git = "https://gitlab.gnome.org/GNOME/libmanette",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Adrien Plazas, Alice Mikhaylenko and the libmanette contributors",
		website = "https://gitlab.gnome.org/GNOME/libmanette",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "manette-test" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libmanette-0.2.so" },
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
			libs = { "libmanette-0.2.so.0" },
			hints = { dnf = "libmanette", pacman = "libmanette", apt = "libmanette-0.2-0" },
		},
	},
	tags = { "c", "library", "gamepad", "input", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libmanette/" .. series .. "/libmanette-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libmanette/" .. series .. "/libmanette-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libgudev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/hidapi:dev",
					"zoi:@main/libevdev",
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
					"zoi:@core/libgudev",
					"zoi:@main/hidapi",
					"zoi:@main/libevdev",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/libmanette",
					-- Its .pc files require these.
					"zoi:@main/hidapi:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libmanette-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libmanette-0.2.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddoc=true", "-Dinstall-tests=false" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (the mapping parser and manager), as Arch Linux
		-- runs them, then the staged library, its backends and typelib.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libmanette-0.2.so.0"
			for l in libhidapi-hidraw libevdev libgudev; do
				readelf -d "$ROOT/usr/lib/libmanette-0.2.so.0" | grep -q "$l"
			done
			test -s "$ROOT/usr/lib/girepository-1.0/Manette-0.2.typelib"
			test -x "$ROOT/usr/bin/manette-test"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libmanette/libmanette.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion manette-0.2)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Manette-0.2.gir"
			test -f "$ROOT/usr/share/vala/vapi/manette-0.2.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
