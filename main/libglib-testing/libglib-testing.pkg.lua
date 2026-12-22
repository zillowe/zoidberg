local version = ZOI.VERSION or "0.2.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the 0.2.0 tag (Arch Linux builds the same tag from
-- git); the hash matches Alpine Linux's APKBUILD (sha512). The archive is
-- not signed (Arch Linux checks the signed git tag).
local sha512 =
	"d5cf69958b61be5b1604d26ad6e1ea29020aba1d93842e32d81c5ee306725711eb4b5780e40b5872022f7904873c04e186593beedf2977b58ef7a5b934faee50"

-- Test harnesses and mock classes for GLib (a D-Bus message queue and a
-- signal logger), which malcontent's tests (@main/malcontent) link, as
-- Arch Linux builds it, with the gtk-doc API reference and upstream's
-- tests in test(), as Arch Linux's check() runs them. Split into main (the
-- library), dev (headers, .so link and pkg-config file) and docs (the API
-- reference).

metadata({
	name = "libglib-testing",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Test harnesses and mock classes for GLib",
	website = "https://gitlab.gnome.org/pwithnall/libglib-testing",
	git = "https://gitlab.gnome.org/pwithnall/libglib-testing",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Philip Withnall",
		website = "https://gitlab.gnome.org/pwithnall/libglib-testing",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libglib-testing-0.so" },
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
			libs = { "libglib-testing-0.so.0" },
			hints = { pacman = "libglib-testing" },
		},
	},
	tags = { "c", "library", "testing", "glib" },
	sources = {
		{
			url = "https://gitlab.gnome.org/pwithnall/libglib-testing/-/archive/"
				.. version
				.. "/libglib-testing-"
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
					-- The D-Bus queue tests start a session bus.
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gtk-doc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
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
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/libglib-testing",
				},
			},
			docs = {},
		},
	},
})

local src = "libglib-testing-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libglib-testing-0.so",
	"usr/lib/pkgconfig",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dinstalled_tests=false" })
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
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libglib-testing-0.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/glib-testing-0/libglib-testing/dbus-queue.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion glib-testing-0)" = "$VER"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/libglib-testing/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
