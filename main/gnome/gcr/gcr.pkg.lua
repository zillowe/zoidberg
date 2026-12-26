local version = ZOI.VERSION or "3.41.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (gcr-3.41.2.sha256sum on download.gnome.org). GNOME publishes no
-- signature for the tarball (Arch Linux builds the signed git tag, which
-- needs a checkout).
local sha256 = "bad10f3c553a0e1854649ab59c5b2434da22ca1a54ae6138f1f53961567e1ab7"
local series = version:match("^(%d+%.%d+)")

-- GCR 3: certificate and key parsing and the GTK 3 crypto UI (gck-1,
-- gcr-base-3, gcr-ui-3) for applications not yet on GCR 4 (Evolution,
-- Seahorse's older users, gnome-keyring's prompts), built as Arch Linux's
-- gcr: libgcrypt, p11-kit, gcr-viewer and gcr-prompter, introspection data,
-- the Vala API and the API reference (gi-docgen). The SSH agent is GCR 4's
-- (@main/gnome/gcr-4), as in Arch (-Dssh_agent=false).
-- Upstream's tests run in test() on a private session bus; as in Arch
-- Linux, their result is not fatal (the secure memory tests fail without
-- an unlimited locked-memory limit).
-- Split into main (the libraries, typelibs, viewer, prompter and data),
-- dev (headers, .so links, pkg-config files, GIRs and vapis) and docs
-- (Arch's gcr-docs).

metadata({
	name = "gcr",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for bits of crypto UI and parsing (GCR 3, GTK 3)",
	website = "https://gitlab.gnome.org/GNOME/gcr",
	git = "https://gitlab.gnome.org/GNOME/gcr",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stef Walter, Niels De Graef and the GCR contributors",
		website = "https://gitlab.gnome.org/GNOME/gcr",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gcr-viewer" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgck-1.so", "libgcr-base-3.so", "libgcr-ui-3.so" },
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
			libs = { "libgck-1.so.0", "libgcr-base-3.so.1", "libgcr-ui-3.so.1" },
			hints = { dnf = "gcr3", pacman = "gcr", apt = "libgcr-ui-3-1" },
		},
	},
	tags = { "c", "library", "crypto", "pkcs11", "gtk", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gcr/" .. series .. "/gcr-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gcr/" .. series .. "/gcr-" .. version .. ".tar.xz",
			},
			sha256 = sha256,
		},
	},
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
					"zoi:@core/libgcrypt",
					"zoi:@core/libsecret",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssh",
					"zoi:@core/p11-kit",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/vala",
					"zoi:@main/gnome/gtk3:dev",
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
					"zoi:@core/libgcrypt",
					"zoi:@core/libsecret",
					"zoi:@core/openssh",
					"zoi:@core/p11-kit",
					"zoi:@main/cairo",
					"zoi:@main/dconf",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/p11-kit",
					"zoi:@main/gnome/gcr",
					"zoi:@main/gnome/gtk3:dev",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
		},
	},
})

local src = "gcr-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgck-1.so",
	"usr/lib/libgcr-base-3.so",
	"usr/lib/libgcr-ui-3.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			-- Set, not looked up: gnupg needs pinentry, which needs GCR.
			"-Dgpg_path=/usr/bin/gpg",
			"-Dgtk_doc=true",
			"-Dssh_agent=false",
		})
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
		-- Upstream's tests, as Arch Linux runs them (not fatal), then the
		-- staged libraries, typelibs, viewer and prompter.
		main = [[
			dbus-run-session -- meson test -C build --print-errorlogs || echo "gcr: some upstream tests failed (not fatal, as in Arch Linux)"
			for l in libgck-1.so.0 libgcr-base-3.so.1 libgcr-ui-3.so.1; do test -e "$ROOT/usr/lib/$l"; done
			readelf -d "$ROOT/usr/lib/libgcr-base-3.so.1" | grep -q 'libgcrypt'
			for t in Gck-1 Gcr-3 GcrUi-3; do test -s "$ROOT/usr/lib/girepository-1.0/$t.typelib"; done
			test -x "$ROOT/usr/bin/gcr-viewer"
			test -x "$ROOT/usr/lib/gcr-prompter"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gcr-3/gcr/gcr.h"
			test -f "$ROOT/usr/include/gck-1/gck/gck.h"
			for p in gck-1 gcr-3 gcr-base-3 gcr-ui-3; do
				test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion $p)" = "$VER"
			done
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
