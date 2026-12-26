local version = ZOI.VERSION or "1.0.12"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitLab's archive of the v1.0.12 tag; the hash matches Arch Linux's
-- PKGBUILD (sha512). Upstream signs nothing.
local sha512 =
	"c953b04a03982bfb08fdbc77b323ea5a43dbb5ad7a7f6802f47711c669bbfd3d8d157f52a242bde2782012f8cce114bc2fe6be5e5394e51cfb2916ac57d9f3e1"

-- As Arch Linux's python-sphinxygen: the script that turns Doxygen's XML
-- into reStructuredText for Sphinx (the API documentation of serd, sord,
-- sratom, lilv and the other drobilla/LV2 libraries), a wheel built with
-- setuptools and installed with installer, and upstream's unit tests
-- (Doxygen, Sphinx and html5lib).

metadata({
	name = "sphinxygen",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Reads Doxygen XML output and emits reStructuredText for Sphinx",
	website = "https://gitlab.com/drobilla/sphinxygen",
	git = "https://gitlab.com/drobilla/sphinxygen",
	license = "0BSD OR ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Robillard",
		website = "https://drobilla.net/",
	},
	bins = { "sphinxygen" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sphinxygen" },
		hints = { pacman = "python-sphinxygen", apt = "python3-sphinxygen" },
	},
	tags = { "python", "documentation", "sphinx", "doxygen" },
	sources = {
		{
			url = "https://gitlab.com/drobilla/sphinxygen/-/archive/v"
				.. version
				.. "/sphinxygen-v"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/doxygen-1.18.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
		optional = {
			"zoi:@main/python/html5lib: HTML5 support",
		},
	},
	test = {
		required = {
			"zoi:@core/doxygen",
			"zoi:@core/python/sphinx",
			"zoi:@main/python/html5lib",
		},
	},
})

local src = "sphinxygen-v" .. version

function prepare()
	sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/doxygen-1.18.patch"]], { SRC = src })
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSES/0BSD.txt")
	zlicense(src .. "/LICENSES/ISC.txt")
end

function test()
	-- Upstream's unit tests, as Arch Linux's check() (they run Doxygen on a
	-- small C header and Sphinx on the result), against the staged
	-- package.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PATH="$ROOT/usr/bin:$PATH" PYTHONPATH="$site" python3 -m unittest discover
		PYTHONPATH="$site" "$ROOT/usr/bin/sphinxygen" --help >/dev/null
	]=],
		{ SRC = src }
	)
	return true
end
