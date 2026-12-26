local version = ZOI.VERSION or "0.11.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- freedesktop.org GitLab's archive of the tag; the hash matches Alpine
-- Linux's APKBUILD (sha512). Arch Linux builds the git tag; upstream signs
-- nothing.
local sha512 =
	"6af6029e6b0fe4cf4eafd4dc46d999856a546f5a5273b3e2d05ca5f253f334124ab35ad2f366e451d48cd833b1054f2d1a3a3e3fb136ead1bf112088cd37beda"

-- uhttpmock, which mocks HTTP(S) web services for libsoup 3 clients' test
-- suites (recording and replaying traffic), as Arch Linux builds it: the
-- library with introspection data, the Vala API and the gtk-doc reference,
-- with upstream's tests (GSettings proxy schemas from
-- @main/gsettings-desktop-schemas, as Alpine Linux). @main/gnome/msgraph
-- runs its test suite with it.
--   main: libuhttpmock-1.0.so.1 and its typelib
--   dev:  the headers, the .so link, the pkg-config file, GIR and vapi
--   docs: the gtk-doc API reference

metadata({
	name = "uhttpmock",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "HTTP web service mocking library for projects which use libsoup",
	website = "https://gitlab.freedesktop.org/pwithnall/uhttpmock",
	git = "https://gitlab.freedesktop.org/pwithnall/uhttpmock.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Philip Withnall",
		website = "https://gitlab.freedesktop.org/pwithnall",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libuhttpmock-1.0.so" },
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
			libs = { "libuhttpmock-1.0.so.1" },
			hints = { dnf = "uhttpmock", pacman = "uhttpmock", apt = "libuhttpmock-1.0-1" },
		},
	},
	tags = { "c", "library", "http", "testing", "gnome" },
	sources = {
		{
			-- GitLab there may send the archive with another compression, which
			-- fails the hash; Gentoo keeps the original.
			url = {
				"https://gitlab.freedesktop.org/pwithnall/uhttpmock/-/archive/"
					.. version
					.. "/uhttpmock-"
					.. version
					.. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/7c/uhttpmock-" .. version .. ".tar.bz2",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					-- the tests' proxy settings
					"zoi:@main/gsettings-desktop-schemas",
					"zoi:@main/libsoup3:dev",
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
					"zoi:@main/libsoup3",
				},
			},
			dev = {
				required = {
					"zoi:@main/libsoup3:dev",
					"zoi:@main/uhttpmock",
				},
			},
			docs = {},
		},
	},
})

local src = "uhttpmock-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libuhttpmock-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dintrospection=true", "-Dvapi=enabled", "-Dgtk_doc=true" })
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
		-- Upstream's tests (Arch Linux's check()), then the staged library
		-- and typelib.
		main = [[
			# GLib looks up the proxy in the settings schemas; an install hook
			# compiles them, which does not run here.
			glib-compile-schemas /usr/share/glib-2.0/schemas
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libuhttpmock-1.0.so.1"
			readelf -d "$ROOT/usr/lib/libuhttpmock-1.0.so.1" | grep -q 'libsoup-3.0'
			test -s "$ROOT/usr/lib/girepository-1.0/Uhm-1.0.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libuhttpmock-1.0/uhttpmock/uhm.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libuhttpmock-1.0)" = "$VER"
			test -f "$ROOT/usr/share/vala/vapi/libuhttpmock-1.0.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/gtk-doc/html/*/index.html >/dev/null]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
