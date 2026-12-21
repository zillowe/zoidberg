local version = ZOI.VERSION or "50.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no tarball
-- signature (Arch Linux builds the git tag).
local sha512 =
	"4a8380d94a13f73181cc9b781d8f875724de4b9567b9b2be07c66abcf21a03b209fbdc28d6756c5c9d546d7f02966617a315e5d45c02f248db417e90137390cd"
local series = version:match("^(%d+)")

-- Document Scanner (simple-scan), as Arch Linux builds it: SANE backends,
-- colour management of scanned pages (colord, with colord's SANE support
-- for device profiles), USB scanner detection (libgusb), WebP export, the
-- man page and the user help. The PackageKit driver installer stays off,
-- as in Arch Linux (packagekit-glib2 is not a dependency there either).

metadata({
	name = "simple-scan",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple scanning utility",
	website = "https://apps.gnome.org/SimpleScan/",
	git = "https://gitlab.gnome.org/GNOME/simple-scan",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Robert Ancell and the Document Scanner contributors",
		website = "https://gitlab.gnome.org/GNOME/simple-scan",
	},
	bins = { "simple-scan" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "simple-scan", pacman = "simple-scan", apt = "simple-scan" },
	},
	tags = { "vala", "gtk", "scanner", "sane", "desktop", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/simple-scan/" .. series .. "/simple-scan-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/simple-scan/" .. series .. "/simple-scan-" .. version .. ".tar.xz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/itstool",
					"zoi:@core/libwebp:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					"zoi:@main/colord:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/libgusb:dev",
					"zoi:@main/sane:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/libwebp",
			"zoi:@core/zlib",
			"zoi:@main/cairo",
			"zoi:@main/colord:libs",
			"zoi:@main/colord:sane",
			"zoi:@main/dconf",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/libgusb",
			"zoi:@main/sane",
		},
	},
})

local src = "simple-scan-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged files.
	meson.test("build")
	sh.run([[
		bin="$ROOT/usr/bin/simple-scan"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libsane'
		readelf -d "$bin" | grep -q 'libcolord'
		readelf -d "$bin" | grep -q 'libwebpmux'
		readelf -d "$bin" | grep -q 'libgusb'
		test -f "$ROOT/usr/share/man/man1/simple-scan.1"
		test -f "$ROOT/usr/share/applications/org.gnome.SimpleScan.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.SimpleScan.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/help/C/simple-scan/index.page"
	]])
	return true
end
