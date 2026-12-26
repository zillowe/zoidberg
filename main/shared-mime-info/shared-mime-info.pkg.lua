local version = ZOI.VERSION or "2.5.1"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitLab's archive of the 2.5.1 tag, as Arch Linux uses it, pinned by
-- hash; the hash matches Fedora's sources file (sha512). Upstream
-- publishes no signature.
local sha512 =
	"042b8e6e54d93b19e34624b30d2ba2808e068bf68d9138103f41f077e805e0de1cfb7a519b643adbe329818ee685506239e918bce169565a0809cf01ccc68ddf"

-- The freedesktop.org MIME type database and update-mime-database, as Arch
-- Linux builds it (with the manual page), and Arch Linux's pacman hooks as
-- Zoi hooks (hooks/): the database is rebuilt when a package installs,
-- upgrades or removes MIME definitions in /usr/share/mime/packages (which
-- includes this package's own freedesktop.org.xml), and its generated files
-- are removed with this package. upstream's test data (a git submodule) is
-- not in the archive, so only the translation checks run, as Arch Linux.

metadata({
	name = "shared-mime-info",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Freedesktop.org shared MIME info database",
	website = "https://www.freedesktop.org/wiki/Specifications/shared-mime-info-spec/",
	git = "https://gitlab.freedesktop.org/xdg/shared-mime-info",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The freedesktop.org shared-mime-info contributors",
		website = "https://gitlab.freedesktop.org/xdg/shared-mime-info",
	},
	bins = { "update-mime-database" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "update-mime-database" },
		hints = { dnf = "shared-mime-info", pacman = "shared-mime-info", apt = "shared-mime-info" },
	},
	tags = { "mime", "desktop", "freedesktop", "database" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/xdg/shared-mime-info/-/archive/"
				.. version
				.. "/shared-mime-info-"
				.. version
				.. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The manual page.
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xmlto",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libxml2",
		},
	},
})

-- The global hook below rebuilds the database after a transaction, but --pure
-- build environments run no global hooks: gdk-pixbuf, and so GTK's tests,
-- recognised no image there. It comes with this package made.
local rebuild = [[
	PKGSYSTEM_ENABLE_FSYNC=0 /usr/bin/update-mime-database /usr/share/mime
]]

hooks({
	post_install = { rebuild },
	post_upgrade = { rebuild },
})

local src = "shared-mime-info-" .. version

function build()
	meson.setup(src, "build", {
		"-Dupdate-mimedb=false",
		"-Dbuild-tests=false",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	for _, hook in ipairs({ "update-mime-database", "shared-mime-info-remove-cache" }) do
		zcp("${pkgluadir}/hooks/" .. hook .. ".hook.yaml", "${pkgstore}/hooks/" .. hook .. ".hook.yaml")
	end
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's checks (the translations, as Arch Linux's check()), then
	-- update-mime-database builds the database from the staged definitions
	-- into a scratch directory, which must know PNG and PDF.
	meson.test("build")
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		ls "$ROOT"/usr/share/man/man1/update-mime-database.1* >/dev/null
		mkdir -p mime-test/packages
		cp "$ROOT/usr/share/mime/packages/freedesktop.org.xml" mime-test/packages/
		PKGSYSTEM_ENABLE_FSYNC=0 "$ROOT/usr/bin/update-mime-database" "$PWD/mime-test"
		test -s mime-test/mime.cache
		grep -q '^image/png:\*\.png' mime-test/globs
		grep -q '^application/pdf' mime-test/types
		test -f "$ROOT/usr/share/pkgconfig/shared-mime-info.pc"
	]])
	return true
end
