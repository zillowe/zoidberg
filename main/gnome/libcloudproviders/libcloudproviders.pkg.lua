local version = ZOI.VERSION or "0.4.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the signed git tag, which needs a checkout).
local sha512 =
	"6c2fb8e9416f3e51f9b4bf18b72aa65a661a94cc028cfa4cc347f3e6d3c0ca563c1c21563b6631b3606b1cdea998d7acfe24cc90efb693954a074b8d24f5f74e"
local series = version:match("^(%d+%.%d+)")

-- The D-Bus API through which cloud storage sync clients (Nextcloud,
-- ownCloud, ...) show their accounts in GTK's file chooser and Nautilus,
-- built as Arch Linux's libcloudproviders: introspection data, the Vala API
-- and the API reference (gi-docgen); upstream's tests run in test() as
-- Arch runs them. Split into main (the library and typelib), dev (headers,
-- .so link, pkg-config file, GIR and vapi) and docs (Arch's
-- libcloudproviders-docs).

metadata({
	name = "libcloudproviders",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "D-Bus API for cloud storage sync clients to expose their services",
	website = "https://gitlab.gnome.org/GNOME/libcloudproviders",
	git = "https://gitlab.gnome.org/GNOME/libcloudproviders",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Carlos Soriano, Julius Härtl, Corentin Noël and the libcloudproviders contributors",
		website = "https://gitlab.gnome.org/GNOME/libcloudproviders",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libcloudproviders.so" },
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
			libs = { "libcloudproviders.so.0" },
			hints = { dnf = "libcloudproviders", pacman = "libcloudproviders", apt = "libcloudproviders0" },
		},
	},
	tags = { "c", "library", "dbus", "cloud", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libcloudproviders/"
					.. series
					.. "/libcloudproviders-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libcloudproviders/"
					.. series
					.. "/libcloudproviders-"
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
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/libcloudproviders",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- dbus-run-session, for a private session bus.
			"zoi:@core/dbus",
		},
	},
})

local src = "libcloudproviders-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libcloudproviders.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocumentation=true", "-Dinstalled-tests=false" })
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library: a collector is created on the session bus
		-- (a private one) and lists no providers.
		main = [[
			test -e "$ROOT/usr/lib/libcloudproviders.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/CloudProviders-0.3.typelib"
			cat > cp-test.c <<'EOF'
#include <cloudproviders.h>
int main(void) {
	CloudProvidersCollector *c = cloud_providers_collector_dup_singleton();
	if (c == NULL) return 1;
	if (cloud_providers_collector_get_providers(c) != NULL) return 2;
	g_object_unref(c);
	return 0;
}
EOF
			cc -o cp-test cp-test.c -I"$SRC/src" -Ibuild/src -L"$ROOT/usr/lib" -l:libcloudproviders.so.0 \
				$(pkg-config --cflags --libs gio-2.0)
			LD_LIBRARY_PATH="$ROOT/usr/lib" dbus-run-session -- ./cp-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/cloudproviders/cloudproviders.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion cloudproviders)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/CloudProviders-0.3.gir"
			test -f "$ROOT/usr/share/vala/vapi/cloudproviders.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	if sub == "main" then
		-- Upstream's tests, as Arch Linux runs them.
		meson.test("build", { "--no-suite", "doc" })
	end
	return true
end
