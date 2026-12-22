local version = ZOI.VERSION or "1.4.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"675d5c33146677f2e1c7925cfa5559c2108ddb9a18a0aadb67686e2e6640a84f67ea64757c773b87ecc44b9b4e8d14e722145450a72128e5a6c5892f528cea1f"
-- Upstream publishes no release tarball (Arch Linux builds the signed git
-- tag, which needs a checkout); the GitLab archive of the release tag is
-- pinned by hash, which matches Gentoo's Manifest (sha512).

-- As Arch Linux builds it (GIR and typelib data, the API reference made
-- with gi-docgen), split as Arch Linux:
--   main: the library, its headers and introspection data
--   docs: the API reference (Arch's libqrtr-glib-docs)

metadata({
	name = "libqrtr-glib",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Qualcomm IPC Router protocol helper library",
	website = "https://gitlab.freedesktop.org/mobile-broadband/libqrtr-glib",
	git = "https://gitlab.freedesktop.org/mobile-broadband/libqrtr-glib",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aleksander Morgado and the libqrtr-glib contributors",
		website = "https://gitlab.freedesktop.org/mobile-broadband/libqrtr-glib",
	},
	provides = { "libqrtr-glib.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libqrtr-glib.so.0" },
			hints = { dnf = "libqrtr-glib", pacman = "libqrtr-glib" },
			private = true,
		},
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	-- Libraries of sub-packages other than the ones above.
	sub_provides = { docs = {} },
	tags = { "c", "library", "glib", "modem", "mobile-broadband" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/mobile-broadband/libqrtr-glib/-/archive/" .. version .. "/libqrtr-glib-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					-- The API reference.
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- The GIR and typelib data.
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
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
				},
			},
			docs = {},
		},
	},
})

local src = "libqrtr-glib-" .. version

function build()
	-- Options as Arch Linux: introspection data and the API reference.
	once.run("built", function()
		meson.setup(src, "build", { "-Dintrospection=true", "-Dgtk_doc=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	meson.install("build")
	if sub == "docs" then
		files.keep({ "usr/share/doc" })
	else
		files.remove({ "usr/share/doc" })
	end
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[find "$ROOT/usr/share/doc" -name index.html | grep -q .]])
		return true
	end
	-- Upstream's tests, as Arch Linux runs them, moved here from build();
	-- then the staged library, header and pkg-config file.
	meson.test("build")
	sh.run([[
		test -e "$ROOT/usr/lib/libqrtr-glib.so.0"
		test -f "$ROOT/usr/lib/pkgconfig/qrtr-glib.pc"
		test -f "$ROOT/usr/include/libqrtr-glib/libqrtr-glib.h"
		test -s "$ROOT/usr/share/gir-1.0/Qrtr-1.0.gir"
		test -s "$ROOT/usr/lib/girepository-1.0/Qrtr-1.0.typelib"
	]])
	return true
end
