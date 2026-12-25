local version = ZOI.VERSION or "4.4.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for the tarball (Arch Linux builds the signed git tag, which needs a
-- checkout).
local sha512 =
	"5bc9ee17b7abdf6b2150263b9c9904182cbf4b346589fd645d646d3ae58cb8f9b4e22428dd5a402da926f5706d91ef092663e809e150b8d5b82f0ef84196b4b7"
local series = version:match("^(%d+%.%d+)")

-- GCR 4: certificate and key parsing, PKCS#11 (gck-2) and the SSH agent
-- of the GNOME session (gnome-keyring, gnome-shell, Seahorse, GNOME
-- Settings), built as Arch Linux's gcr-4: GnuTLS for crypto, p11-kit, the
-- gcr-ssh-agent systemd user units, gcr-viewer-gtk4, introspection data,
-- the Vala API and the API reference (gi-docgen).
-- Upstream's tests run in test() on a private session bus; as in Arch
-- Linux, their result is not fatal (the secure memory tests fail without
-- an unlimited locked-memory limit).
-- Split into main (the libraries, typelibs, SSH agent and askpass),
-- viewer (gcr-viewer-gtk4, which needs GTK 4: optional in Arch), dev
-- (headers, .so links, pkg-config files, GIRs and vapis) and docs (Arch's
-- gcr-4-docs).

metadata({
	name = "gcr-4",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for bits of crypto UI and parsing (GCR 4)",
	website = "https://gitlab.gnome.org/GNOME/gcr",
	git = "https://gitlab.gnome.org/GNOME/gcr",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stef Walter, Niels De Graef, Dhanuka Warusadura and the GCR contributors",
		website = "https://gitlab.gnome.org/GNOME/gcr",
	},
	sub_packages = { "main", "viewer", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		viewer = { "gcr-viewer-gtk4" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgck-2.so", "libgcr-4.so" },
		viewer = {},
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
			libs = { "libgck-2.so.2", "libgcr-4.so.4" },
			hints = { dnf = "gcr-libs", pacman = "gcr-4", apt = "libgcr-4-4" },
		},
	},
	tags = { "c", "library", "crypto", "pkcs11", "ssh", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gcr/" .. series .. "/gcr-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gcr/" .. series .. "/gcr-" .. version .. ".tar.xz",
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
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnutls",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libsecret",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssh",
					"zoi:@core/p11-kit",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/vala",
					"zoi:@main/gnome/gtk4:dev",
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
					"zoi:@core/gnutls",
					"zoi:@core/libsecret",
					"zoi:@core/openssh",
					"zoi:@core/p11-kit",
					"zoi:@core/systemd:libs",
				},
				optional = {
					"zoi:@main/gnome/gcr-4:viewer: the certificate viewer (gcr-viewer-gtk4)",
				},
			},
			viewer = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gcr-4",
					"zoi:@main/gnome/gtk4",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/p11-kit",
					"zoi:@main/gnome/gcr-4",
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

-- The users' SSH agent, not a service of the system.
service({
	units = {
		systemd = { "gcr-ssh-agent.socket" },
	},
})

local src = "gcr-" .. version
local viewer_files = {
	"usr/bin/gcr-viewer-gtk4",
}
local dev_files = {
	"usr/include",
	"usr/lib/libgck-2.so",
	"usr/lib/libgcr-4.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dcrypto=gnutls",
			-- Set, not looked up: gnupg needs pinentry, which needs GCR.
			"-Dgpg_path=/usr/bin/gpg",
			"-Dgtk4=true",
			"-Dgtk_doc=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(viewer_files)
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "viewer" then
		files.keep(viewer_files)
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
		-- staged libraries, typelibs, SSH agent and its units.
		main = [[
			dbus-run-session -- meson test -C build --print-errorlogs || echo "gcr-4: some upstream tests failed (not fatal, as in Arch Linux)"
			for l in libgck-2.so.2 libgcr-4.so.4; do test -e "$ROOT/usr/lib/$l"; done
			readelf -d "$ROOT/usr/lib/libgcr-4.so.4" | grep -q 'libgnutls'
			for t in Gck-2 Gcr-4; do test -s "$ROOT/usr/lib/girepository-1.0/$t.typelib"; done
			test -x "$ROOT/usr/lib/gcr-ssh-agent"
			test -f "$ROOT/usr/lib/systemd/user/gcr-ssh-agent.socket"
		]],
		viewer = [[test -x "$ROOT/usr/bin/gcr-viewer-gtk4"]],
		dev = [[
			test -f "$ROOT/usr/include/gcr-4/gcr/gcr.h"
			test -f "$ROOT/usr/include/gck-2/gck/gck.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gcr-4)" = "$VER"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
