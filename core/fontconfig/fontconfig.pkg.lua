local version = ZOI.VERSION or "2.18.4"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums. Upstream publishes the release tarball
-- unsigned (Arch Linux builds the signed git tag, which needs a checkout).
local sha512 =
	"53b2759536963c649ef3950a94eb9971e9f2e3b96d8cc4e3265d4c3c2d14cb5cffa528435f04d5b22d0f43534e24e11c6e05822c933c77a58cb3a70dad2608d5"

-- As Arch Linux builds it (Expat for the configuration, the bitmap and
-- sub-pixel configurations left to the user), with the upstream commit Arch
-- cherry-picks (patches/) and its pacman hook as a Zoi hook (hooks/): the font
-- cache is refreshed when fonts or configurations change. Differences: the
-- default configuration links stay in /etc/fonts/conf.d, as upstream
-- installs them (Arch moves them to conf.default and syncs them from a
-- hook); and the tests do not download external fonts or run in bubblewrap.
-- The manual pages and HTML documentation are built as Arch Linux does
-- (docbook-utils, the DocBook SGML DTD and perl-SGMLS; no text or PDF
-- versions).

metadata({
	name = "fontconfig",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for configuring and customizing font access",
	website = "https://www.freedesktop.org/wiki/Software/fontconfig/",
	git = "https://gitlab.freedesktop.org/fontconfig/fontconfig",
	license = "HPND AND Unicode-DFS-2016",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Keith Packard, Akira TAGOH and the fontconfig contributors",
		website = "https://www.freedesktop.org/wiki/Software/fontconfig/",
	},
	bins = {
		"fc-cache",
		"fc-cat",
		"fc-conflist",
		"fc-list",
		"fc-match",
		"fc-pattern",
		"fc-query",
		"fc-scan",
		"fc-validate",
	},
	provides = { "libfontconfig.so" },
	backup = { "${usrroot}/etc/fonts/fonts.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libfontconfig.so.1" },
		hints = { dnf = "fontconfig", pacman = "fontconfig" },
	},
	tags = { "c", "library", "font" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/api/v4/projects/890/packages/generic/fontconfig/"
				.. version
				.. "/fontconfig-"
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
					-- the manual pages and HTML documentation
					"zoi:@core/docbook-sgml",
					"zoi:@core/docbook-utils",
					"zoi:@core/expat",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gperf",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/perl/sgmls",
					"zoi:@core/pkgconf",
					-- the generators of the language and case tables
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/expat",
			"zoi:@core/freetype2",
			"zoi:@core/glibc",
		},
	},
})

local src = "fontconfig-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	meson.setup(src, "build", {
		"-Dbitmap-conf=noinstall",
		"-Ddefault-sub-pixel-rendering=noinstall",
		"-Dxml-backend=expat",
		"-Ddoc=enabled",
		"-Ddoc-man=enabled",
		"-Ddoc-html=enabled",
		"-Ddoc-txt=disabled",
		"-Ddoc-pdf=disabled",
		"-Dtests-external-fonts=disabled",
		"-Dtests-bwrap=disabled",
		"-Dfontations=disabled",
		"-Diconv=disabled",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zcp("${pkgluadir}/hooks/fc-cache.hook.yaml", "${pkgstore}/hooks/fc-cache.hook.yaml")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, then the staged tools parse a pattern and read the
	-- staged configuration.
	sh.run([[
		meson test -C build --print-errorlogs
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		export FONTCONFIG_FILE="$ROOT/etc/fonts/fonts.conf"
		test -L "$ROOT/etc/fonts/conf.d/10-hinting-slight.conf"
		test -f "$ROOT/usr/share/man/man5/fonts-conf.5"
		test -f "$ROOT/usr/share/man/man1/fc-cache.1"
		test -f "$ROOT/usr/share/man/man3/FcPatternCreate.3"
		test -f "$ROOT/usr/share/doc/fontconfig/fontconfig-user.html"
		test ! -e "$ROOT/etc/fonts/conf.d/10-sub-pixel-none.conf"
		"$ROOT/usr/bin/fc-pattern" 'DejaVu Sans:bold' | grep -q 'family: "DejaVu Sans"'
		"$ROOT/usr/bin/fc-conflist" >/dev/null
		test "$("$ROOT/usr/bin/fc-cache" --version 2>&1 | grep -o '[0-9][0-9.]*' | head -1)" = "$VER"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" fontconfig
	]], { VER = version })
	return true
end
