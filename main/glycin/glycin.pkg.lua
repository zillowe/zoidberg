-- TRIAL-REDUCED: without libheif; builds gdk-pixbuf2 against it. Never for main.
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
	sub_packages = { "main" },
	main_subs = { "main" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	tags = { "rust", "library", "image", "sandbox", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/glycin/" .. series .. "/glycin-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/glycin/" .. series .. "/glycin-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
		{ url = "https://download.gnome.org/sources/gdk-pixbuf/2.44/gdk-pixbuf-2.44.8.tar.xz", sha512 = "5fa8066abbfc29d7d9f07d95af2cfa2668e90381ecf1055ea449d35661b997d55e84e64ae1dedc14cf13d66912d05b1398075c560ce1aeeea7ae60a7d73c873a" },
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
					"zoi:@core/bubblewrap",
					"zoi:@main/shared-mime-info",
					"zoi:@core/libjpeg-turbo",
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
			"-Dloaders=glycin-image-rs,glycin-jxl,glycin-svg",
			"-Dlibglycin=true",
			"-Dlibglycin-gtk4=false",
			"-Dglycin-thumbnailer=true",
			"-Dintrospection=true",
			"-Dvapi=false",
			"-Dcapi_docs=false",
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
			export CARGO_PROFILE_RELEASE_LTO=false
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
		files.remove({ "usr/include", "usr/lib/libglycin-2.so", "usr/lib/pkgconfig", "usr/share/gir-1.0" })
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

function test()
	sh.run([=[
		set +e; trap - ERR
		say() { echo "GLY $*"; }
		say "id $(id -u) $(grep -E '^(Seccomp|NoNewPrivs|CapEff)' /proc/self/status | tr -s '\t\n' '  ') zoi in env: $(env | cut -d= -f1 | tr '\n' ' ')"
		w=0; touch /usr/.w 2>/dev/null && w=1; say "/usr writable: $w"
		say "bwrap as glycin calls it:"
		bwrap --unshare-all --die-with-parent --chdir / --ro-bind /usr /usr --dev /dev --symlink /usr/lib /lib64 --symlink /usr/lib /lib --tmpfs /tmp /usr/bin/true && say "bwrap OK" || say "bwrap FAILS $?"
		CARGO_NET_OFFLINE=true meson install -C build --no-rebuild >/dev/null && say "installed" || say "install FAILS"
		ls /usr/share/glycin-loaders/2+/conf.d /usr/lib/glycin-loaders/2+
		test -s /usr/share/mime/mime.cache || PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
		mkdir -p img; cat > img/t.svg <<'X'
<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8"><rect width="8" height="8" fill="#ff8800"/></svg>
X
		rsvg-convert img/t.svg -o img/t.png; { printf 'P6\n8 8\n255\n'; for i in $(seq 64); do printf '\377\210\000'; done; } > img/t.ppm
		command -v cjpeg >/dev/null && cjpeg img/t.ppm > img/t.jpg
		# Every call of the sandbox leaves a line.
		mv /usr/bin/bwrap /usr/bin/bwrap.real
		printf '#!/bin/bash\necho "$*" >> /tmp/bwrap.log\nexec /usr/bin/bwrap.real "$@"\n' > /usr/bin/bwrap; chmod 755 /usr/bin/bwrap
		for f in png svg jpg; do [ -s img/t.$f ] || continue; : > /tmp/bwrap.log
			RUST_LOG=glycin=debug timeout 60 glycin-thumbnailer -i "file://$PWD/img/t.$f" -o img/out-$f.png -s 64 2>&1 | tail -15; say "thumbnailer $f: $(test -s img/out-$f.png && echo OK || echo FAILS), sandbox calls $(wc -l < /tmp/bwrap.log)"; done
		head -c 1500 /tmp/bwrap.log; echo
		P=$(ls -d gdk-pixbuf-*/ | head -1); say "building $P"
		meson setup "$P" pb --prefix=/usr --libdir=lib --buildtype=release -Dbuiltin_loaders=all -Ddocumentation=false -Dgif=disabled -Dglycin=enabled -Dgtk_doc=false -Dinstalled_tests=false -Dintrospection=enabled -Djpeg=disabled -Dman=false -Dothers=enabled -Dpng=disabled -Dthumbnailer=disabled -Dtiff=disabled >pb.log 2>&1 && meson compile -C pb >>pb.log 2>&1 && say "gdk-pixbuf2 built" || { say "gdk-pixbuf2 build FAILS"; tail -30 pb.log; }
		meson test -C pb --no-suite slow --print-errorlogs 2>&1 | tail -60; say "upstream's tests: above"
		export LD_LIBRARY_PATH="$PWD/pb/gdk-pixbuf"
		for f in png svg jpg; do [ -s img/t.$f ] || continue; : > /tmp/bwrap.log
			timeout 60 pb/gdk-pixbuf/gdk-pixbuf-csource --raw --name=t img/t.$f > img/$f.h 2> img/$f.err; say "gdk-pixbuf $f: $(grep -cF '\377\210\0' img/$f.h) line(s) of the colour, sandbox calls $(wc -l < /tmp/bwrap.log) $(head -c 400 img/$f.err)"; done
		say done
	]=], {})
	return true
end
