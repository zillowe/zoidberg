local version = ZOI.VERSION or "1.38.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"e0f163b8ef45d80b9de3a74db1c8502761772a9510c9def3169b6f10ef04ce1c7dced2b4e9b6509cd68742dc6e26210b2e74000d99a8e7cb1ab3a7e843c415ca"
-- Upstream publishes no release tarball (Arch Linux builds the signed git
-- tag, which needs a checkout); the GitLab archive of the release tag is
-- pinned by hash. Gentoo and Alpine Linux publish no sha512 for this
-- version's archive, so the hash was computed from the downloaded file.

-- As Arch Linux builds it (QMI over MBIM, QRTR, RMNET links, udev, GIR and
-- typelib data, the API reference made with gi-docgen, manual pages made
-- with help2man), split as Arch Linux:
--   main: the library, qmicli and the other tools, headers and
--         introspection data
--   docs: the API reference (Arch's libqmi-docs)

metadata({
	name = "libqmi",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "QMI modem protocol helper library",
	website = "https://www.freedesktop.org/wiki/Software/libqmi/",
	git = "https://gitlab.freedesktop.org/mobile-broadband/libqmi",
	-- The library is LGPL, the qmicli, qmi-network and qmi-firmware-update
	-- tools GPL.
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aleksander Morgado and the libqmi contributors",
		website = "https://gitlab.freedesktop.org/mobile-broadband/libqmi",
	},
	bins = {
		"qmi-firmware-update",
		"qmi-network",
		"qmicli",
	},
	provides = { "libqmi-glib.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libqmi-glib.so.5" },
			hints = { dnf = "libqmi", pacman = "libqmi" },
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
			url = "https://gitlab.freedesktop.org/mobile-broadband/libqmi/-/archive/" .. version .. "/libqmi-" .. version .. ".tar.bz2",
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
					-- The API reference.
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- The GIR and typelib data (with libmbim's and
					-- libqrtr-glib's GIRs).
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/help2man",
					"zoi:@core/libgudev",
					"zoi:@core/libmbim",
					"zoi:@core/libqrtr-glib",
					"zoi:@core/linux-api-headers",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd:libs",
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
					"zoi:@core/libgudev",
					"zoi:@core/libmbim",
					"zoi:@core/libqrtr-glib",
				},
			},
			docs = {},
		},
	},
})

local src = "libqmi-" .. version

function build()
	-- Options as Arch Linux (QMI over MBIM, QRTR, RMNET links and udev
	-- support, introspection data, the API reference and the manual pages).
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dmbim_qmux=true",
			"-Dqrtr=true",
			"-Drmnet=true",
			"-Dudev=true",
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
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
	if sub == "docs" then
		files.keep({ "usr/share/doc" })
		return
	end
	-- The API reference goes to docs; NEWS and the README are staged after.
	files.remove({ "usr/share/doc" })
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[find "$ROOT/usr/share/doc" -name index.html | grep -q .]])
		return true
	end
	-- Upstream's tests (message building and parsing), as Arch Linux runs
	-- them, moved here from build(); then the staged tools and their
	-- manual pages. Talking to a modem needs a device.
	meson.test("build")
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		test -f "$ROOT/usr/lib/pkgconfig/qmi-glib.pc"
		test -x "$ROOT/usr/lib/qmi-proxy"
		"$ROOT/usr/bin/qmicli" --version
		"$ROOT/usr/bin/qmicli" --help-all | grep -q -- '--dms-get-ids'
		ls "$ROOT"/usr/share/man/man1/qmicli.1* >/dev/null
		test -s "$ROOT/usr/share/gir-1.0/Qmi-1.0.gir"
		test -s "$ROOT/usr/lib/girepository-1.0/Qmi-1.0.typelib"
	]])
	return true
end
