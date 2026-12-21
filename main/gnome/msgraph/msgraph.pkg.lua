local version = ZOI.VERSION or "0.3.5"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"23f8f83df26709263e00a314cd399bd574b06436b46de10fc37a0b9364946d2896db8ddfeed520734b4552394b8f7e29dc0ec6fdf39966c92f492a608b585773"
local series = version:match("^(%d+%.%d+)")

-- A GObject library for Microsoft's Graph API (OneDrive in gvfs, Microsoft
-- 365 accounts from GNOME Online Accounts), built as Arch Linux's msgraph:
-- libsoup 3, JSON-GLib, GOA authentication, introspection data and the API
-- reference (gi-docgen).
-- Upstream's tests replay recorded HTTP traffic with uhttpmock
-- (@main/uhttpmock) and run, as Arch Linux's check(); test() then checks
-- the staged library.
-- Split into main (the library and typelib), dev (headers, .so link,
-- pkg-config file and GIR) and docs (Arch's msgraph-docs).

metadata({
	name = "msgraph",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for accessing the Microsoft Graph API",
	website = "https://gitlab.gnome.org/GNOME/msgraph",
	git = "https://gitlab.gnome.org/GNOME/msgraph",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jan-Michael Brummer and the msgraph contributors",
		website = "https://gitlab.gnome.org/GNOME/msgraph",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libmsgraph-1.so" },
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
			hints = { dnf = "msgraph", pacman = "msgraph", apt = "libmsgraph-1-1" },
		},
	},
	tags = { "c", "library", "web", "microsoft", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/msgraph/" .. series .. "/msgraph-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/msgraph/" .. series .. "/msgraph-" .. version .. ".tar.xz",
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
					"zoi:@core/json-glib:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/gnome/gnome-online-accounts:dev",
					"zoi:@main/libsoup3:dev",
					-- upstream's tests
					"zoi:@main/uhttpmock:dev",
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
					"zoi:@core/json-glib",
					"zoi:@main/gnome/gnome-online-accounts:libgoa",
					"zoi:@main/libsoup3",
				},
			},
			dev = {
				required = {
					"zoi:@core/json-glib:dev",
					"zoi:@main/gnome/gnome-online-accounts:dev",
					"zoi:@main/gnome/msgraph",
					"zoi:@main/libsoup3:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "msgraph-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libmsgraph-1.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dgtk_doc=true", "-Dtests=true" })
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
		main = [[
			meson test -C build --print-errorlogs
			ls "$ROOT"/usr/lib/libmsgraph-1.so.* >/dev/null
			readelf -d "$ROOT"/usr/lib/libmsgraph-1.so.? | grep -q 'libgoa-1.0'
			test -s "$ROOT/usr/lib/girepository-1.0/Msg-1.typelib"
		]],
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion msgraph-1)" = "$VER"
			test -d "$ROOT/usr/include/msg"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
