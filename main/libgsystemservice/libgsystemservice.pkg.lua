local version = ZOI.VERSION or "0.3.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the 0.3.0 tag (Arch Linux builds the same tag from
-- git); the hash matches Alpine Linux's APKBUILD (sha512). Upstream signs
-- nothing.
local sha512 =
	"ad422be588a223ac966dba9e745042581a695923c3368ee45435f91150cd0b624de99e6a2ad567ffb7c0601aa1eb1e4ae2dbcd7d2f5385d4b98c3d7941fa22a1"

-- Common components for D-Bus system services (malcontent's daemons,
-- @main/malcontent), as Arch Linux builds it: libsystemd notification,
-- polkit and the gtk-doc API reference, with upstream's tests in test(),
-- as Arch Linux's check() runs them. Split into main (the library), dev
-- (headers, .so link and pkg-config file) and docs (the API reference).

metadata({
	name = "libgsystemservice",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Common components for building D-Bus system services",
	website = "https://gitlab.gnome.org/pwithnall/libgsystemservice",
	git = "https://gitlab.gnome.org/pwithnall/libgsystemservice",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Philip Withnall",
		website = "https://gitlab.gnome.org/pwithnall/libgsystemservice",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgsystemservice-0.so" },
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
			libs = { "libgsystemservice-0.so.0" },
			hints = { pacman = "libgsystemservice" },
		},
	},
	tags = { "c", "library", "dbus", "daemon" },
	sources = {
		{
			url = "https://gitlab.gnome.org/pwithnall/libgsystemservice/-/archive/"
				.. version
				.. "/libgsystemservice-"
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gtk-doc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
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
					"zoi:@core/polkit",
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@main/libgsystemservice",
				},
			},
			docs = {},
		},
	},
})

local src = "libgsystemservice-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgsystemservice-0.so",
	"usr/lib/pkgconfig",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dgtk_doc=true", "-Dinstalled_tests=false" })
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

	-- COPYING is a link to this file.
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libgsystemservice-0.so.0"
			readelf -d "$ROOT/usr/lib/libgsystemservice-0.so.0" | grep -q 'libsystemd'
		]],
		dev = [[
			test -f "$ROOT/usr/include/gsystemservice-0/libgsystemservice/service.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gsystemservice-0)" = "$VER"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/libgsystemservice/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
