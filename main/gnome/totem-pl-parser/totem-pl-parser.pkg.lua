local version = ZOI.VERSION or "3.26.7"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"e1c348d672414559f0816560ad40047abebc39ef403cb4bb058efc33b5a5920ff13a17ad4d1c004af1c430d0d816c3e104f8fe02eda8f844d888a1c066889385"
local series = version:match("^(%d+%.%d+)")

-- The playlist parser of GNOME's media applications (Grilo, Totem,
-- Rhythmbox), as Arch Linux builds totem-pl-parser: libtotem-plparser (M3U,
-- PLS, XSPF, ASX, podcasts; ISO images through libarchive, encrypted Amazon
-- AMZ files through libgcrypt, charset detection with uchardet) and
-- libtotem-plparser-mini, introspection data and the gtk-doc reference.
-- Split into main (the libraries and typelib), dev (headers, .so links,
-- pkg-config files and GIR) and docs.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/totem-pl-parser/" .. series .. "/totem-pl-parser-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/totem-pl-parser/" .. series .. "/totem-pl-parser-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "totem-pl-parser",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple GObject-based library to parse and save a host of playlist formats",
	website = "https://gitlab.gnome.org/GNOME/totem-pl-parser",
	git = "https://gitlab.gnome.org/GNOME/totem-pl-parser",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bastien Nocera and the totem-pl-parser contributors",
		website = "https://gitlab.gnome.org/GNOME/totem-pl-parser",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libtotem-plparser.so", "libtotem-plparser-mini.so" },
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
			libs = { "libtotem-plparser.so.18", "libtotem-plparser-mini.so.18" },
			hints = { dnf = "totem-pl-parser", pacman = "totem-pl-parser", apt = "libtotem-plparser18" },
		},
	},
	tags = { "c", "library", "playlist", "multimedia", "gnome" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libarchive",
					"zoi:@core/libgcrypt",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/uchardet",
				},
			},
		},
	},
	test = {
		required = {
			-- dbus-run-session, the tests' session bus (as Arch Linux).
			"zoi:@core/dbus",
			"zoi:@main/shared-mime-info",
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
					"zoi:@core/libgcrypt",
					"zoi:@core/libxml2",
					"zoi:@core/uchardet",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/totem-pl-parser",
				},
			},
			docs = {},
		},
	},
})

local src = "totem-pl-parser-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libtotem-plparser.so",
	"usr/lib/libtotem-plparser-mini.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = {
	"usr/share/gtk-doc",
}

function build()
	once.run("built", function()
		-- The tests that need HTTP are skipped when GIO has none (it comes
		-- with gvfs), but the variable that says so is never set to false.
		sh.run(
			[[
			sed -i 's/^\tgboolean http_supported;/\tgboolean http_supported = FALSE;/' "$SRC/plparse/tests/utils.c"
			grep -q 'http_supported = FALSE;' "$SRC/plparse/tests/utils.c"
		]],
			{ SRC = src }
		)
		meson.setup(src, "build", {
			"-Denable-gtk-doc=true",
			"-Denable-libarchive=yes",
			"-Denable-libgcrypt=yes",
			"-Denable-uchardet=yes",
			"-Dintrospection=true",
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

	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's parser tests, as Arch Linux's check() runs them (local
		-- volume monitor, a session bus), then the staged libraries.
		main = [[
			# The tests need the MIME database, which a hook builds on installed
			# systems; hooks do not run in the build's.
			test -s /usr/share/mime/mime.cache ||
				PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
			GIO_USE_VOLUME_MONITOR=unix dbus-run-session -- meson test -C build --print-errorlogs
			readelf -d "$ROOT/usr/lib/libtotem-plparser.so.18" | grep -q 'libarchive'
			readelf -d "$ROOT/usr/lib/libtotem-plparser.so.18" | grep -q 'libuchardet'
			test -e "$ROOT/usr/lib/libtotem-plparser-mini.so.18"
			test -s "$ROOT/usr/lib/girepository-1.0/TotemPlParser-1.0.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/totem-pl-parser/1/plparser/totem-pl-parser.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion totem-plparser)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/TotemPlParser-1.0.gir"
		]],
		docs = [[test -f "$ROOT/usr/share/gtk-doc/html/totem-pl-parser/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
