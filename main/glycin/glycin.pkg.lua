local version = ZOI.VERSION or "2.2.6"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512).
-- GNOME publishes no signature for it (Arch Linux builds the git tag,
-- unsigned). It no longer carries the crates: build() fetches those of
-- Cargo.lock, as Arch Linux does, and then runs offline.
local sha512 =
	"96bc2d7f15f71e4011858a4b457e8c5621a8f4ccf8ea8f44868b32c01abf1ee84beb3fbe8cb1844fbad20c77e9012a39a5c0cf6aee39150caf42baf21bd54b73"
local series = version:match("^(%d+%.%d+)")

-- Sandboxed image decoding, as Arch Linux builds its glycin pkgbase:
-- libglycin (the C API, with introspection data, the Vala API and the API
-- reference), the loaders (HEIF/AVIF with libheif, JPEG XL with libjxl, SVG
-- with librsvg, and image-rs for PNG, JPEG, GIF, WebP, TIFF, BMP, ICO, QOI,
-- TGA, EXR and the rest), each run in a bubblewrap sandbox with a seccomp
-- filter, glycin-thumbnailer, and libglycin-gtk4 (GdkTexture loading for
-- GTK 4 applications). gdk-pixbuf2 loads its images through it.
-- Upstream's tests are not run: they need the separate test-images
-- repository Arch Linux fetches from git, so test() checks the staged files
-- instead.
--
-- Build cycle: the SVG loader links librsvg, librsvg links gdk-pixbuf2,
-- and gdk-pixbuf2 links libglycin (as in Arch Linux). The very first
-- build breaks it on gdk-pixbuf2's side: @main/gdk-pixbuf2's first build
-- (its first_build switch) uses its own loaders instead of glycin, then
-- librsvg, this recipe, and gdk-pixbuf2 with first_build = false.
--
-- Split into main (libglycin, the loaders and their configuration, the
-- thumbnailer and the typelib), gtk4 (libglycin-gtk4 and its typelib,
-- Arch's glycin-gtk4), dev (headers, .so links, pkg-config files, GIRs and
-- vapis) and docs (Arch's glycin-docs).

metadata({
	name = "glycin",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Sandboxed and extendable image decoding",
	website = "https://gnome.pages.gitlab.gnome.org/glycin/",
	git = "https://gitlab.gnome.org/GNOME/glycin",
	license = "MPL-2.0 OR LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sophie Herold and the glycin contributors",
		website = "https://gitlab.gnome.org/GNOME/glycin",
	},
	sub_packages = { "main", "gtk4", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "glycin-thumbnailer" },
		gtk4 = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libglycin-2.so" },
		gtk4 = { "libglycin-gtk4-2.so" },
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
			libs = { "libglycin-2.so.0" },
			hints = { dnf = "glycin-libs", pacman = "glycin" },
		},
		gtk4 = {
			libs = { "libglycin-gtk4-2.so.0" },
			hints = { dnf = "glycin-gtk4-libs", pacman = "glycin-gtk4" },
		},
	},
	tags = { "rust", "library", "image", "sandbox", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/glycin/" .. series .. "/glycin-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/glycin/" .. series .. "/glycin-" .. version .. ".tar.xz",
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
					"zoi:@core/fontconfig",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libseccomp",
					-- bindgen, for the libheif and libjxl crates.
					"zoi:@core/llvm:clang",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/vala",
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/librsvg:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- The loaders' sandbox.
					"zoi:@core/bubblewrap",
					"zoi:@core/fontconfig",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libjxl",
					"zoi:@core/libseccomp",
					"zoi:@main/cairo",
					"zoi:@main/libheif",
					"zoi:@main/librsvg",
				},
			},
			gtk4 = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libseccomp",
					"zoi:@main/glycin",
					"zoi:@main/gnome/gtk4",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/glycin",
					"zoi:@main/glycin:gtk4",
					"zoi:@main/gnome/gtk4:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "glycin-" .. version
local gtk4_files = {
	"usr/lib/libglycin-gtk4-2.so.*",
	"usr/lib/girepository-1.0/GlyGtk4-2.typelib",
}
local dev_files = {
	"usr/include",
	"usr/lib/libglycin-2.so",
	"usr/lib/libglycin-gtk4-2.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dglycin-loaders=true",
			"-Dloaders=glycin-heif,glycin-image-rs,glycin-jxl,glycin-svg",
			"-Dlibglycin=true",
			"-Dlibglycin-gtk4=true",
			"-Dglycin-thumbnailer=true",
			"-Dintrospection=true",
			"-Dvapi=true",
			"-Dcapi_docs=true",
			"-Dtests=false",
		})
		-- The crates (`cargo fetch --locked`, checked against the lock file's
		-- hashes) into the cargo-home Meson's Cargo uses; then Arch Linux's
		-- Cargo profile, offline.
		sh.run(
			[[
			CARGO_HOME="$PWD/build/cargo-home" cargo fetch --locked \
				--manifest-path "$SRC/Cargo.toml" --target "$(rustc -vV | sed -n 's/host: //p')"
			export CARGO_NET_OFFLINE=true
			export CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
			meson compile -C build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[CARGO_NET_OFFLINE=true meson install -C build --no-rebuild --destdir "$ROOT"]])
	if sub == "main" then
		files.remove(gtk4_files)
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "gtk4" then
		files.keep(gtk4_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE-MPL-2.0")
	zlicense(src .. "/LICENSE-LGPL-2.1")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Every loader is installed with its configuration (which points at
		-- its path under /usr/lib), the SVG and HEIF loaders link their
		-- libraries, and libglycin uses seccomp.
		main = [[
			dir="$ROOT/usr/lib/glycin-loaders/2+"
			for loader in glycin-heif glycin-image-rs glycin-jxl glycin-svg; do
				test -x "$dir/$loader"
				conf="$ROOT/usr/share/glycin-loaders/2+/conf.d/$loader.conf"
				test -f "$conf"
				grep -q "^Exec=/usr/lib/glycin-loaders/2+/$loader$" "$conf"
			done
			grep -q 'image/png' "$ROOT/usr/share/glycin-loaders/2+/conf.d/glycin-image-rs.conf"
			readelf -d "$dir/glycin-svg" | grep -q 'librsvg-2'
			readelf -d "$dir/glycin-heif" | grep -q 'libheif'
			readelf -d "$dir/glycin-jxl" | grep -q 'libjxl'
			test -e "$ROOT/usr/lib/libglycin-2.so.0"
			readelf -d "$ROOT/usr/lib/libglycin-2.so.0" | grep -q 'libseccomp'
			test -x "$ROOT/usr/bin/glycin-thumbnailer"
			test -s "$ROOT/usr/lib/girepository-1.0/Gly-2.typelib"
		]],
		gtk4 = [[
			test -e "$ROOT/usr/lib/libglycin-gtk4-2.so.0"
			readelf -d "$ROOT/usr/lib/libglycin-gtk4-2.so.0" | grep -q 'libgtk-4'
			test -s "$ROOT/usr/lib/girepository-1.0/GlyGtk4-2.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/glycin-2/glycin.h"
			test -f "$ROOT/usr/include/glycin-gtk4-2/glycin-gtk4.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion glycin-gtk4-2)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion glycin-2)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Gly-2.gir"
			test -f "$ROOT/usr/share/vala/vapi/glycin-2.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
