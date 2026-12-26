local version = ZOI.VERSION or "2.63.4"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). Upstream signs its git tags with SSH keys only
-- (Arch Linux builds 2.63.5 from git, with no published tarball hash).
local sha512 =
	"ef9c4beedbff41678e870d0e55cd07164a01f3c9bbf5b4ddd24ab9772d0831e6a6fe13723503f2cbd7529cc4b9f1ebbc5b29f01deb23b45af27b73c3f8477df3"
local series = version:match("^(%d+%.%d+)")

-- As Arch Linux builds it: the C library (built with cargo-c), the GdkPixbuf
-- API, embedded AVIF images (dav1d), rsvg-convert with its manual page,
-- the introspection data, the Vala API and the API reference (gi-docgen),
-- with upstream's tests. Unlike Arch Linux's, with the gdk-pixbuf loader:
-- there gdk-pixbuf loads SVG through glycin, which @main/gdk-pixbuf2 is built
-- without so far, and GTK's own icons are SVG images. Its thumbnailer is
-- left out, as gdk-pixbuf2's program for it is not built.
-- Build cycle with glycin and gdk-pixbuf2: see @main/glycin.
-- Split into main (librsvg, the typelib and rsvg-convert), dev (headers,
-- .so link, pkg-config file, GIR and vapi) and docs (Arch's librsvg-docs).

metadata({
	name = "librsvg",
	repo = "main",
	version = version,
	-- As in Arch Linux, whose earlier librsvg versions had larger numbers.
	epoch = 2,
	revision = "3",
	debug = { sub_package = true },
	description = "SVG rendering library",
	website = "https://gitlab.gnome.org/GNOME/librsvg",
	git = "https://gitlab.gnome.org/GNOME/librsvg",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Federico Mena Quintero and the librsvg contributors",
		website = "https://gitlab.gnome.org/GNOME/librsvg",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "rsvg-convert" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "librsvg-2.so" },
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
			libs = { "librsvg-2.so.2" },
			commands = { "rsvg-convert" },
			hints = { dnf = "librsvg2", pacman = "librsvg", apt = "librsvg2-2" },
		},
	},
	tags = { "rust", "library", "svg", "graphics", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/librsvg/" .. series .. "/librsvg-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/librsvg/" .. series .. "/librsvg-" .. version .. ".tar.xz",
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
					"zoi:@core/cargo-c",
					"zoi:@core/dav1d:dev",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/harfbuzz",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- The manual page (rst2man).
					"zoi:@core/python/docutils",
					"zoi:@core/rust",
					"zoi:@core/vala",
					"zoi:@main/cairo:dev",
					-- Fonts for upstream's reference tests (Arch Linux's
					-- checkdepends).
					"zoi:@main/fonts/ttf-dejavu",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dav1d",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/libxml2",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					-- librsvg-2.0.pc requires dav1d.pc and Pango's: without
					-- them pkg-config gives no compiler flags.
					"zoi:@core/dav1d:dev",
					"zoi:@core/glib2:devel",
					"zoi:@main/cairo:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/librsvg",
					"zoi:@main/pango:dev",
				},
			},
			docs = {},
		},
	},
})

-- @main/gdk-pixbuf2's global hook refreshes the loader cache when loaders
-- are installed, upgraded or removed, but --pure build environments run no
-- global hooks.
local refresh = [[
	if [ -x /usr/bin/gdk-pixbuf-query-loaders ]; then
		/usr/bin/gdk-pixbuf-query-loaders --update-cache
	fi
]]

hooks({
	post_install = { refresh },
	post_upgrade = { refresh },
})

local src = "librsvg-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/librsvg-2.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
-- Arch Linux's Cargo profile; the vendored crates, offline.
local cargo_env = [[
	export CARGO_HOME="$PWD/cargo-home" CARGO_NET_OFFLINE=true
	export CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
]]

function prepare()
	once.run("prepared", function()
		-- The crates of Cargo.lock (`cargo fetch --locked`, checked against the
		-- lock file's hashes), so the build runs offline.
		sh.run(
			[[
			export CARGO_HOME="$PWD/cargo-home"
			cargo fetch --locked --manifest-path "$SRC/Cargo.toml" --target "$(rustc -vV | sed -n 's/host: //p')"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Davif=enabled",
			"-Dpixbuf=enabled",
			"-Dpixbuf-loader=enabled",
			"-Drsvg-convert=enabled",
			"-Ddocs=enabled",
			"-Dintrospection=enabled",
			"-Dvala=enabled",
			"-Dtests=true",
		})
		sh.run(cargo_env .. [[meson compile -C build -j"$(nproc)"]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(cargo_env .. [[meson install -C build --no-rebuild --destdir "$ROOT"
		rm -r "$ROOT/usr/share/thumbnailers"
		# Made on the installed system.
		rm -f "$ROOT/usr/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache"
	]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then rsvg-convert renders
		-- an SVG with text to PNG and PDF with the staged library, and
		-- gdk-pixbuf reads it with the staged loader.
		main = cargo_env .. [[
			meson test -C build --print-errorlogs --no-rebuild
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/librsvg-2.so.2"
			readelf -d "$ROOT/usr/lib/librsvg-2.so.2" | grep -q 'libgdk_pixbuf-2.0'
			test -s "$ROOT/usr/lib/girepository-1.0/Rsvg-2.0.typelib"
			ls "$ROOT"/usr/share/man/man1/rsvg-convert.1* >/dev/null
			cat > rsvg-test.svg <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" width="64" height="32">
  <rect width="64" height="32" fill="#f80"/>
  <text x="4" y="22" font-family="DejaVu Sans" font-size="16">Zoi</text>
</svg>
EOF
			"$ROOT/usr/bin/rsvg-convert" -o rsvg-test.png rsvg-test.svg
			head -c 8 rsvg-test.png | grep -q 'PNG'
			"$ROOT/usr/bin/rsvg-convert" -f pdf -o rsvg-test.pdf rsvg-test.svg
			head -c 5 rsvg-test.pdf | grep -q '%PDF'
			"$ROOT/usr/bin/rsvg-convert" --version | grep -q "$VER"
			# gdk-pixbuf tells image formats by the MIME database.
			PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
			GDK_PIXBUF_MODULEDIR="$ROOT/usr/lib/gdk-pixbuf-2.0/2.10.0/loaders" \
				gdk-pixbuf-query-loaders > rsvg-loaders.cache
			grep -q 'image/svg+xml' rsvg-loaders.cache
			GDK_PIXBUF_MODULE_FILE="$PWD/rsvg-loaders.cache" \
				gdk-pixbuf-csource --raw --name=rsvg_test rsvg-test.svg > rsvg-test.h
			grep -qF '\377\210\0\377' rsvg-test.h
		]],
		dev = [[
			test -f "$ROOT/usr/include/librsvg-2.0/librsvg/rsvg.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion librsvg-2.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Rsvg-2.0.gir"
			test -f "$ROOT/usr/share/vala/vapi/librsvg-2.0.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/Rsvg-2.0/index.html >/dev/null]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
