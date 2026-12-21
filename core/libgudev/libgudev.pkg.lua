local version = ZOI.VERSION or "238"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"684061b4fc64a6ea3dd1ac34835279330c7eb2728fad6e3a9d34c0d501be3103d0f96c6d6866c8e257a0027e4f78a6314cb8ba81cda5ddf42ee9ea1a576ec5dc"
-- GNOME publishes unsigned release tarballs (Arch Linux builds the git tag
-- instead). The tarball is pinned by hash, which matches Gentoo's Manifest
-- and Alpine Linux's APKBUILD (sha512).

-- As Arch Linux builds it (GIR and typelib data, Vala bindings, the gtk-doc
-- API reference and the tests under umockdev), split as Arch Linux:
--   main: the library, its headers, introspection data and Vala API
--   docs: the gtk-doc API reference (Arch's libgudev-docs)
-- Build cycle: umockdev build-depends on libgudev, and libgudev's tests on
-- umockdev. umockdev was built against libgudev without tests and is
-- published, so CI builds this with it; umockdev does not have to be
-- rebuilt after this.

metadata({
	name = "libgudev",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "GObject bindings for libudev",
	website = "https://gitlab.gnome.org/GNOME/libgudev",
	git = "https://gitlab.gnome.org/GNOME/libgudev",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libgudev contributors",
		website = "https://gitlab.gnome.org/GNOME/libgudev",
	},
	provides = { "libgudev-1.0.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libgudev-1.0.so.0" },
			hints = { dnf = "libgudev", pacman = "libgudev" },
			private = true,
		},
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	-- Libraries of sub-packages other than the ones above.
	sub_provides = { docs = {} },
	tags = { "c", "library", "glib", "udev", "hardware" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libgudev/" .. version .. "/libgudev-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libgudev/" .. version .. "/libgudev-" .. version .. ".tar.xz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- Some tests need a UTF-8 locale.
					"zoi:@core/glibc:locales",
					-- The GIR and typelib data.
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					-- The API reference.
					"zoi:@core/gtk-doc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd:libs",
					"zoi:@core/tar",
					-- The tests (mocked devices).
					"zoi:@core/umockdev",
					"zoi:@core/umockdev:dev",
					-- The Vala bindings (vapigen).
					"zoi:@core/vala",
					"zoi:@core/xz",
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
					"zoi:@core/systemd:libs",
				},
			},
			docs = {},
		},
	},
})

local src = "libgudev-" .. version

function build()
	-- Options as Arch Linux (introspection, Vala and tests at their enabled
	-- defaults, the gtk-doc API reference).
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dintrospection=enabled",
			"-Dvapi=enabled",
			"-Dgtk_doc=true",
			"-Dtests=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	meson.install("build")
	if sub == "docs" then
		files.keep({ "usr/share/gtk-doc" })
	else
		files.remove({ "usr/share/gtk-doc" })
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[test -s "$ROOT/usr/share/gtk-doc/html/gudev/index.html"]])
		return true
	end
	-- Upstream's tests, with mocked devices (umockdev), as Arch Linux.
	meson.test("build")
	-- A program built against the staged library makes a udev client and
	-- enumerates devices from /sys (whatever the build machine has).
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/gudev-1.0.pc"
		test -s "$ROOT/usr/share/gir-1.0/GUdev-1.0.gir"
		test -s "$ROOT/usr/lib/girepository-1.0/GUdev-1.0.typelib"
		test -s "$ROOT/usr/share/vala/vapi/gudev-1.0.vapi"
		w="$(mktemp -d "$PWD/gudev-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <gudev/gudev.h>
int main(void)
{
	GUdevClient *c = g_udev_client_new(NULL);
	if (!c)
		return 1;
	GList *l = g_udev_client_query_by_subsystem(c, NULL);
	g_list_free_full(l, g_object_unref);
	g_object_unref(c);
	return 0;
}
C
		gcc t.c -o t -I"$ROOT/usr/include/gudev-1.0" \
			$(pkg-config --cflags glib-2.0 gobject-2.0) \
			-L"$ROOT/usr/lib" -lgudev-1.0 $(pkg-config --libs glib-2.0 gobject-2.0)
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
