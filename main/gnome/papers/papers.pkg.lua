local version = ZOI.VERSION or "51.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned, and fetches the crates).
local sha512 =
	"835f28d9c01a59a720c2dba4cd8fdb5b7c97a4cfbdad97023eccb5069ba0e04a573f4a742a3ae019a19d3459cbca6d36fa43fe68a1ca52efb100001c5cb70895"
local series = version:match("^(%d+)")

-- Papers, GNOME's document viewer, as Arch Linux builds its papers
-- pkgbase: the Rust application (gtk-rs) on its C libraries libppsdocument
-- and libppsview, backends for PDF (poppler), DjVu (djvulibre), TIFF and
-- comic books (libarchive), XMP metadata (exempi), annotations with spell
-- checking (libspelling) and GtkSourceView, the previewer, the thumbnailer,
-- the file properties page for Files (the nautilus extension), sysprof
-- marks, introspection data, the user help and the libraries' API reference
-- (gi-docgen, Arch's papers-lib-docs). The crates come from Cargo.lock:
-- prepare() fetches them into the build directory's cargo-home, where the
-- build's Cargo looks for them. The document-based tests need upstream's
-- separate test-data repository (a git submodule Arch Linux checks out, not
-- in the tarball), so they are off (-Dfile_tests=false); the other tests
-- run.
-- Split into main (the programs, libraries, backends, typelibs and the
-- extension), dev (headers, .so links, pkg-config files and GIRs) and docs.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/papers/" .. series .. "/papers-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/papers/" .. series .. "/papers-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "papers",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Document viewer (PDF, DjVu, TIFF, comics)",
	website = "https://apps.gnome.org/Papers/",
	git = "https://gitlab.gnome.org/GNOME/papers",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pablo Correa Gómez, Qiu Wenbo and the Papers contributors",
		website = "https://gitlab.gnome.org/GNOME/papers",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "papers", "papers-previewer", "papers-thumbnailer" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libppsdocument-4.0.so", "libppsview-4.0.so" },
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
			hints = { dnf = "papers", pacman = "papers", apt = "papers" },
		},
	},
	tags = { "rust", "c", "gtk", "pdf", "documents", "desktop", "gnome" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/itstool",
					"zoi:@core/libarchive",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/libtiff:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@main/appstream",
					"zoi:@main/cairo:dev",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/djvulibre:dev",
					"zoi:@main/exempi:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/gtksourceview5:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libspelling:dev",
					"zoi:@main/gnome/nautilus:dev",
					"zoi:@main/poppler:dev",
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
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/dconf",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/exempi",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/libarchive",
					"zoi:@core/libtiff",
					"zoi:@main/cairo",
					"zoi:@main/djvulibre",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtksourceview5",
					"zoi:@main/gnome/libspelling",
					"zoi:@main/gnome/nautilus:libnautilus-extension",
					"zoi:@main/graphene",
					"zoi:@main/pango",
					"zoi:@main/poppler:glib",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/papers",
				},
			},
			docs = {},
		},
	},
})

local src = "papers-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libppsdocument-4.0.so",
	"usr/lib/libppsview-4.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = {
	"usr/share/doc",
}

function prepare()
	once.run("prepared", function()
		-- The crates of Cargo.lock (`cargo fetch --locked`, checked against the
		-- lock file's hashes) into the cargo-home the build's Cargo uses, as
		-- Arch Linux does; the build then runs offline.
		sh.run([[
			export CARGO_HOME="$PWD/build/cargo-home"
			cargo fetch --locked --manifest-path "$SRC/Cargo.toml" --target "$(rustc -vV | sed -n 's/host: //p')"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dnautilus=true",
			"-Dcomics=enabled",
			"-Ddjvu=enabled",
			"-Dpdf=enabled",
			"-Dtiff=enabled",
			"-Dkeyring=enabled",
			"-Dspell_check=enabled",
			"-Dsysprof=enabled",
			"-Dtests=true",
			"-Dfile_tests=false",
			"-Ddocumentation=true",
			"-Duser_doc=true",
		})
		-- Arch Linux's Cargo profile; the fetched crates, offline.
		sh.run([[
			export CARGO_NET_OFFLINE=true
			export CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
			meson compile -C build -j"$(nproc)"
		]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[CARGO_NET_OFFLINE=true meson install -C build --no-rebuild --destdir "$ROOT"]])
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
		-- Upstream's tests (as Arch Linux's check(), without the
		-- document-based ones), then the staged files.
		main = [[
			CARGO_NET_OFFLINE=true meson test -C build --print-errorlogs --no-rebuild
			test -x "$ROOT/usr/bin/papers"
			test -x "$ROOT/usr/bin/papers-thumbnailer"
			test -x "$ROOT/usr/bin/papers-previewer"
			backends=$(echo "$ROOT"/usr/lib/papers/*/backends)
			for b in pdf djvu tiff comics; do ls "$backends"/lib*$b*.so >/dev/null; done
			ls "$ROOT"/usr/lib/nautilus/extensions-4/*papers*.so >/dev/null
			test -f "$ROOT/usr/share/thumbnailers/papers.thumbnailer"
			test -f "$ROOT/usr/share/applications/org.gnome.Papers.desktop"
			test -f "$ROOT/usr/share/metainfo/org.gnome.Papers.metainfo.xml"
			test -f "$ROOT/usr/share/help/C/papers/index.page"
		]],
		dev = [[
			test -d "$ROOT/usr/include/papers"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists papers-view-4.0
		]],
		docs = [[ls -d "$ROOT"/usr/share/doc/*papers* >/dev/null || ls -d "$ROOT"/usr/share/doc/Pps* >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
