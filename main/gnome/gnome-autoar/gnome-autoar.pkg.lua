local version = ZOI.VERSION or "0.5.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "5a9563aba7076c6c0b78399c0d913a7d13d84f369aa683dfaa8b0917a02280275087c564e49f9aa2ceca2365d118cf2ab4df6dcb5cdcb06b24c4ccfcbaeca855"
local series = version:match("^(%d+%.%d+)")
local abi = version:match("^(%d+)")

-- Automatic archive creation and extraction for GNOME (Files and GNOME
-- Shell use it), as Arch Linux builds it: libgnome-autoar-0 on libarchive,
-- with introspection data, the Vala API and the API reference (gi-docgen).
-- Upstream's tests run in test() as Arch Linux runs them.
--   main: the library and its typelib
--   dev:  headers, .so links, pkg-config files, GIRs and vapis
--   docs: the API reference (Arch's gnome-autoar-docs)

metadata({
	name = "gnome-autoar",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Automatic archives creating and extracting library",
	website = "https://gitlab.gnome.org/GNOME/gnome-autoar",
	git = "https://gitlab.gnome.org/GNOME/gnome-autoar",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ting-Wei Lan and the gnome-autoar contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-autoar",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgnome-autoar-" .. abi .. ".so" },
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
			libs = { "libgnome-autoar-0.so.0" },
			hints = { dnf = "gnome-autoar", pacman = "gnome-autoar", apt = "libgnome-autoar-0-0" },
		},
	},
	tags = { "c", "library", "archive", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-autoar/"
					.. series
					.. "/gnome-autoar-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-autoar/"
					.. series
					.. "/gnome-autoar-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/libarchive",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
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
					"zoi:@core/libarchive",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/libarchive",
					"zoi:@main/gnome/gnome-autoar",
				},
			},
			docs = {},
		},
	},
})

local src = "gnome-autoar-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgnome-autoar-*.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocs=true", "-Dtests=true", "-Dvapi=true" })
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
		-- Upstream's tests, as Arch Linux runs them, then the staged
		-- libraries and typelibs.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libgnome-autoar-0.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/GnomeAutoar-0.1.typelib"
			readelf -d "$ROOT/usr/lib/libgnome-autoar-0.so.0" | grep -q 'libarchive'
		]],
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gnome-autoar-0)" = "$VER"
			ls "$ROOT"/usr/share/vala/vapi/gnome-autoar-0.vapi >/dev/null
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
