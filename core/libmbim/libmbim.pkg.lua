local version = ZOI.VERSION or "1.34.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"cfa024a7ddeea3194405749fa2f52a9833eec3234a3c1784f91e59d6857bd92adae286df2b154b4083cf8ac10d7e81b302424aa6486bfc70bc776da36bbd642c"
-- Upstream publishes no release tarball (Arch Linux builds the signed git
-- tag, which needs a checkout); the GitLab archive of the release tag is
-- pinned by hash, which matches Gentoo's Manifest (sha512).

-- As Arch Linux builds it (GIR and typelib data, the gtk-doc API reference,
-- manual pages made with help2man), split as Arch Linux:
--   main: the library, mbimcli, mbim-network, mbim-proxy, headers and
--         introspection data
--   docs: the API reference (Arch's libmbim-docs)

metadata({
	name = "libmbim",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "MBIM modem protocol helper library",
	website = "https://www.freedesktop.org/wiki/Software/libmbim/",
	git = "https://gitlab.freedesktop.org/mobile-broadband/libmbim",
	-- The library is LGPL, the mbimcli and mbim-network tools GPL.
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aleksander Morgado and the libmbim contributors",
		website = "https://gitlab.freedesktop.org/mobile-broadband/libmbim",
	},
	bins = {
		"mbim-network",
		"mbimcli",
	},
	provides = { "libmbim-glib.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libmbim-glib.so.4" },
			hints = { dnf = "libmbim", pacman = "libmbim" },
			private = true,
		},
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	-- Binaries and libraries of sub-packages other than the ones above.
	sub_bins = { docs = {} },
	sub_provides = { docs = {} },
	tags = { "c", "library", "glib", "modem", "mobile-broadband" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/mobile-broadband/libmbim/-/archive/" .. version .. "/libmbim-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- The GIR and typelib data.
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					-- The API reference.
					"zoi:@core/gtk-doc",
					"zoi:@core/help2man",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			docs = {},
		},
	},
})

local src = "libmbim-" .. version

function build()
	-- Options as Arch Linux: introspection data, the API reference
	-- (gtk-doc) and the manual pages (help2man).
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dintrospection=true",
			"-Dgtk_doc=true",
			"-Dman=true",
			"-Dbash_completion=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	meson.install("build")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	if sub == "docs" then
		files.keep({ "usr/share/gtk-doc" })
		return
	end
	files.remove({ "usr/share/gtk-doc" })
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[test -s "$ROOT/usr/share/gtk-doc/html/libmbim-glib/index.html"]])
		return true
	end
	-- Upstream's tests (message building and parsing), as Arch Linux runs
	-- them, moved here from build(); then the staged tools and their
	-- manual pages. Talking to a modem needs a device.
	meson.test("build")
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		test -f "$ROOT/usr/lib/pkgconfig/mbim-glib.pc"
		test -x "$ROOT/usr/lib/mbim-proxy"
		"$ROOT/usr/bin/mbimcli" --version
		"$ROOT/usr/bin/mbimcli" --help-all | grep -q -- '--query-device-caps'
		ls "$ROOT"/usr/share/man/man1/mbimcli.1* >/dev/null
		test -s "$ROOT/usr/share/gir-1.0/Mbim-1.0.gir"
		test -s "$ROOT/usr/lib/girepository-1.0/Mbim-1.0.typelib"
	]])
	return true
end
