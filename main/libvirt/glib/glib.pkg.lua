local version = ZOI.VERSION or "5.0.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Arch Linux's PKGBUILD (sha512). It is also checked against its signature,
-- made with the key Arch Linux lists (Daniel P. Berrangé).
local sha512 =
	"bb09474c0d6d4bc00844e7a1ede882f0834d0810804b70b8f8607f2e764f72cc9da14883794e58dd53640433ffaecc13dd3c1c147b82e86fa2fdca6e5903933c"
local signing_keys = { "DAF3A6FDB26B62912D0E8E3FBE86EBB415104FDF" }

-- libvirt for GLib programs, as Arch Linux builds libvirt-glib: its events
-- in the main loop (libvirt-glib), machines as objects (libvirt-gobject) and
-- their XML (libvirt-gconfig), with introspection data, which virt-manager
-- uses, and Vala APIs.
--   main: the libraries, typelibs and translations
--   dev:  headers, .so links, pkg-config files, GIRs and vapis
--   docs: the API reference (gtk-doc)

metadata({
	name = "glib",
	repo = "main/libvirt",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GLib bindings for libvirt",
	website = "https://libvirt.org/",
	git = "https://gitlab.com/libvirt/libvirt-glib",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libvirt developers",
		website = "https://libvirt.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_provides = {
		main = { "libvirt-gconfig-1.0.so", "libvirt-glib-1.0.so", "libvirt-gobject-1.0.so" },
		dev = {},
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
			libs = { "libvirt-gconfig-1.0.so.0", "libvirt-glib-1.0.so.0", "libvirt-gobject-1.0.so.0" },
			hints = { dnf = "libvirt-gobject", pacman = "libvirt-glib", apt = "libvirt-gobject-1.0-0" },
		},
	},
	tags = { "c", "library", "gobject", "virtualization" },
	sources = {
		{
			url = "https://download.libvirt.org/glib/libvirt-glib-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/vala",
					"zoi:@main/libvirt:dev",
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
					"zoi:@core/libxml2",
					"zoi:@main/libvirt:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/libxml2",
					"zoi:@main/libvirt/glib",
					"zoi:@main/libvirt:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libvirt-glib-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libvirt-gconfig-1.0.so",
	"usr/lib/libvirt-glib-1.0.so",
	"usr/lib/libvirt-gobject-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dgit_werror=disabled", "-Drpath=disabled" })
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
		-- Upstream's tests (as Arch Linux's check()), then the staged files.
		main = [[
			meson test -C build --print-errorlogs
			test -s "$ROOT/usr/lib/girepository-1.0/LibvirtGLib-1.0.typelib"
			test -s "$ROOT/usr/lib/girepository-1.0/LibvirtGObject-1.0.typelib"
			readelf -d "$ROOT/usr/lib/libvirt-glib-1.0.so.0" | grep -q 'libvirt.so.0'
		]],
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libvirt-gobject-1.0)" = "$VER"
			test -s "$ROOT/usr/share/vala/vapi/libvirt-glib-1.0.vapi"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/Libvirt-glib"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
