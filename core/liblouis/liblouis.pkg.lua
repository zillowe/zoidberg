local version = ZOI.VERSION or "3.40.0"
local autotools = REQUIRE("autotools")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The release tarball (Arch Linux builds the signed git tag; the tarball
-- itself is not signed). The hash is Alpine Linux's (liblouis 3.40.0
-- APKBUILD sha512sums).
local sha512 =
	"cbf21d307479f90b0232f5aef8772edd32cc0a80eef5792dc14b2de5081bb786a4a57e36b551fd76c340ba2b0d4a5bf07208b508a24d97b3c07a2f43684871c2"

-- As Arch Linux builds it: 32-bit Unicode characters (--enable-ucs4),
-- libyaml for the YAML test tool, and the Python bindings. The tarball
-- ships configure, so it is not regenerated (Arch Linux builds from git).
-- Alpine Linux's patch adds the test file missing from the tarball, so the
-- test suite runs complete.

metadata({
	name = "liblouis",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Braille translator and back-translator library",
	website = "https://liblouis.io/",
	git = "https://github.com/liblouis/liblouis",
	-- The library is LGPL; the tools and tests GPL.
	license = "GPL-3.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Egli, John J. Boyer and the liblouis contributors",
		website = "https://liblouis.io/",
	},
	bins = {
		"lou_allround",
		"lou_checkhyphens",
		"lou_checktable",
		"lou_checkyaml",
		"lou_debug",
		"lou_tableinfo",
		"lou_trace",
		"lou_translate",
	},
	provides = { "liblouis.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "liblouis.so.20" },
		hints = { dnf = "liblouis", pacman = "liblouis" },
	},
	tags = { "c", "library", "braille", "accessibility" },
	sources = {
		{
			url = "https://github.com/liblouis/liblouis/releases/download/v" .. version .. "/liblouis-" .. version .. ".tar.gz",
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
					"zoi:@core/help2man",
					"zoi:@core/libyaml",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libyaml",
		},
		optional = {
			"zoi:@core/python:for the Python bindings (louis)",
		},
	},
})

local src = "liblouis-" .. version

function prepare()
	sh.run(
		[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-add-missing-es-math-8dots-test.patch"]],
		{ SRC = src }
	)
end

function build()
	-- Arch Linux's options.
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--disable-static",
		"--enable-ucs4",
	})
	autotools.as_needed(src)
	autotools.make(src)
	python.build(src .. "/python")
end

function package()
	autotools.install(src)
	python.install(src .. "/python")
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it; the Python bindings'
	-- tests, as Alpine Linux runs them; then a translation with the staged
	-- tool and tables.
	autotools.check(src)
	sh.run(
		[[
		cd "$SRC/python"
		LD_LIBRARY_PATH="$PWD/../liblouis/.libs" LOUIS_TABLEPATH="$PWD/../tables" \
			python3 -m unittest tests/test_louis.py
		cd - >/dev/null
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/lou_translate" --version | grep -qF "$VER"
		out="$(printf 'hello\n' | LOUIS_TABLEPATH="$ROOT/usr/share/liblouis/tables" \
			"$ROOT/usr/bin/lou_translate" --forward en-us-g1.ctb)"
		test "$out" = "hello"
		test -f "$ROOT/usr/lib/pkgconfig/liblouis.pc"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
