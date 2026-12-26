local version = ZOI.VERSION or "1.29.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash is the one
-- Arch Linux's PKGBUILD lists (sha256), and the tarball is checked against
-- its signature with the key Arch Linux lists (Christoph Reiter).
local sha256 = "3e69fff74fe64f5ba2dfa31f67c6bdf26413342574047437d2ac520d35e9a489"
local signing_keys = { "0EBF782C5D53F7E5FB02A66746BD761F7A49B0EC" }

-- Python bindings for cairo (PyGObject's cairo integration, GTK
-- applications in Python), built with Meson as Arch Linux's python-cairo,
-- with the Sphinx manual, split as Arch:
--   main: the cairo module, the py3cairo.h header and pkg-config file (as
--         Arch, for C extensions such as PyGObject)
--   docs: the HTML manual (Arch's python-cairo-docs)
-- Upstream's pytest suite runs in test(), as Arch Linux runs it in check().

metadata({
	name = "pycairo",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings for the cairo graphics library",
	website = "https://pycairo.readthedocs.io/",
	git = "https://github.com/pygobject/pycairo",
	license = "LGPL-2.1-only OR MPL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christoph Reiter and the Pycairo contributors",
		website = "https://github.com/pygobject/pycairo",
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		docs = {},
	},
	sub_provides = {
		main = {},
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "python3-cairo", pacman = "python-cairo", apt = "python3-cairo" },
		},
	},
	tags = { "python", "c", "library", "graphics", "cairo" },
	sources = {
		{
			url = "https://github.com/pygobject/pycairo/releases/download/v"
				.. version
				.. "/pycairo-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
			sig = ".sig",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- The manual.
					"zoi:@core/python/sphinx",
					"zoi:@core/python/sphinx-rtd-theme",
					"zoi:@main/cairo:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/cairo",
					"zoi:@main/cairo:dev",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "pycairo-" .. version
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dtests=true" })
		meson.compile("build")
		-- As Arch Linux: the manual, with Sphinx.
		sh.run(
			[[
			python -m sphinx -b html "$SRC/docs" docs-html
			rm -rf docs-html/.doctrees
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	sh.run([[
		install -d "$ROOT/usr/share/doc/pycairo"
		cp -r docs-html "$ROOT/usr/share/doc/pycairo/html"
	]])
	if sub == "main" then
		files.remove(docs_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING-LGPL-2.1")
	zlicense(src .. "/COPYING-MPL-1.1")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged module draws into an image surface and writes a PNG,
		-- and the header and pkg-config file for C extensions are there.
		main = [=[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pycairo') == sys.argv[1], version('pycairo')
import cairo
s = cairo.ImageSurface(cairo.FORMAT_ARGB32, 16, 16)
cr = cairo.Context(s)
cr.set_source_rgb(1, 0, 0)
cr.paint()
s.write_to_png('zoi-test.png')
assert s.get_data()[2] == 255
PY
			test -s zoi-test.png
			test -f "$ROOT/usr/include/pycairo/py3cairo.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" py3cairo
		]=],
		docs = [[test -s "$ROOT/usr/share/doc/pycairo/html/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	if sub == "main" then
		-- Upstream's tests, as Arch Linux runs them.
		meson.test("build")
	end
	return true
end
