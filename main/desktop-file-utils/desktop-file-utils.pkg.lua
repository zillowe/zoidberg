local version = ZOI.VERSION or "0.29"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512). Arch Linux builds the git tag instead (signed by Hans Petter
-- Jansson, which needs a checkout).
local sha512 =
	"3fe17cc42dd43f3ba35c2a873de2d172dd19c506d439d6cfd73c753105f1b923c26507e93fa7c577ea14985612002e633b3e0e9168debb69110aa72c92dcbd80"

-- desktop-file-validate, desktop-file-install/edit and
-- update-desktop-database, as Arch Linux builds them, with upstream's tests
-- and Arch Linux's pacman hook as a Zoi hook (hooks/): the MIME type cache
-- of /usr/share/applications is refreshed when packages install, upgrade
-- or remove desktop entries.

metadata({
	name = "desktop-file-utils",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Command-line utilities for working with desktop entries",
	website = "https://www.freedesktop.org/wiki/Software/desktop-file-utils",
	git = "https://gitlab.freedesktop.org/xdg/desktop-file-utils",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The freedesktop.org desktop-file-utils contributors",
		website = "https://gitlab.freedesktop.org/xdg/desktop-file-utils",
	},
	bins = {
		"desktop-file-edit",
		"desktop-file-install",
		"desktop-file-validate",
		"update-desktop-database",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "desktop-file-validate", "update-desktop-database" },
		hints = { dnf = "desktop-file-utils", pacman = "desktop-file-utils", apt = "desktop-file-utils" },
	},
	tags = { "c", "cli", "desktop", "freedesktop" },
	sources = {
		{
			url = "https://www.freedesktop.org/software/desktop-file-utils/releases/desktop-file-utils-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
		},
	},
})

local src = "desktop-file-utils-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	zcp("${pkgluadir}/hooks/update-desktop-database.hook.yaml", "${pkgstore}/hooks/update-desktop-database.hook.yaml")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (Arch Linux's check()), then the staged programs on
	-- a good and a broken desktop entry, and update-desktop-database on a
	-- scratch directory.
	meson.test("build")
	sh.run([[
		mkdir -p dfu-test
		cat > dfu-test/zoi-test.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Zoi Test
Exec=true %f
MimeType=image/x-zoi-test;
EOF
		"$ROOT/usr/bin/desktop-file-validate" dfu-test/zoi-test.desktop
		printf '[Desktop Entry]\nName=Broken\n' > dfu-broken.desktop
		! "$ROOT/usr/bin/desktop-file-validate" dfu-broken.desktop
		"$ROOT/usr/bin/update-desktop-database" dfu-test
		grep -q '^image/x-zoi-test=zoi-test.desktop;' dfu-test/mimeinfo.cache
		ls "$ROOT"/usr/share/man/man1/desktop-file-validate.1* >/dev/null
	]])
	return true
end
