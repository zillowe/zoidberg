local version = ZOI.VERSION or "0.8.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file and Gentoo's Manifest (sha512). Upstream signs
-- nothing.
local sha512 =
	"2fc4253d8ab95aeb8512e2009a7e7c44c810f219470bfae4ae628ed4295fd9ed35f6ed902377d1c539e265b4d94f681d362a0a9b87067c8ed3625ebd7d7e1b6b"

-- paps converts UTF-8 text to PostScript, PDF or SVG with Pango (any
-- script and font fontconfig finds, page sizes from libpaper), and
-- src-to-paps feeds it syntax-highlighted source. Built as Fedora and
-- Gentoo build it (Arch Linux does not package it), with Gentoo's fix for
-- src-to-paps' default data directory. Left out: Fedora's texttopaps
-- sub-package, a CUPS filter built from the old 0.6.8 release with some
-- twenty patches (cups-filters' texttopdf does that job in Zoidberg).
-- Upstream's tests compare PDF text through poppler and need generated
-- locales; test() converts text instead.

metadata({
	name = "paps",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Unicode-aware text to PostScript converter",
	website = "https://github.com/dov/paps",
	git = "https://github.com/dov/paps",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dov Grobgeld",
		website = "https://github.com/dov/paps",
	},
	bins = { "paps", "src-to-paps" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "paps" },
		hints = { dnf = "paps", apt = "paps" },
	},
	tags = { "c++", "cli", "printing", "postscript", "pango" },
	sources = {
		{
			url = "https://github.com/dov/paps/releases/download/v"
				.. version
				.. "/paps-"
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
					"zoi:@core/fmt",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@main/cairo:dev",
					"zoi:@main/libpaper:dev",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fmt",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			-- src-to-paps
			"zoi:@core/python",
			"zoi:@main/cairo",
			"zoi:@main/libpaper",
			"zoi:@main/pango",
		},
	},
	test = {
		required = {
			-- a font for the test page
			"zoi:@main/fonts/ttf-dejavu",
		},
	},
})

local src = "paps-" .. version

function prepare()
	once.run("prepared", function()
		-- As Gentoo: src-to-paps' default outlang directory under /usr.
		sh.run(
			[[
			sed -e "/^pango_outlang_path =/s@/usr/local@/usr@" -i "$SRC/scripts/src-to-paps"
			grep -q '^pango_outlang_path = .*/usr/share' "$SRC/scripts/src-to-paps"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING.LIB")
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/README.md")
end

function test()
	-- UTF-8 text in several scripts converted to PostScript and to PDF by
	-- the staged paps.
	sh.run(
		[[
		P="$ROOT/usr/bin/paps"
		# paps reads its input in the locale's encoding.
		export LC_ALL=C.UTF-8
		"$P" --version 2>&1 | grep -F "$VER"
		printf 'Hello Zoi\nΚαλημέρα\nПривет\n' > t.txt
		"$P" t.txt -o t.ps
		head -c 4 t.ps | grep -q '%!PS'
		"$P" --format=pdf t.txt -o t.pdf
		head -c 5 t.pdf | grep -q '%PDF-'
		test -x "$ROOT/usr/bin/src-to-paps"
		readelf -d "$P" | grep -q 'libpaper'
	]],
		{ VER = version }
	)
	return true
end
