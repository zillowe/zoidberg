local version = ZOI.VERSION or "1.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"f31428ae3315675c7789eba1a92081a2155babc6d2b229482c2d2f2891e9bb50a182a589adaa5b2afee8c2d08c170946ba3eb3b4f76d219be92ba1876eff4b36"
-- GitHub's archive of the 1.1.0 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream signs nothing.

-- As Arch Linux's python-mypy_extensions: a wheel built with flit-core and
-- installed with installer, and upstream's tests (as Alpine Linux runs
-- them). patches/ has upstream's fix for Python 3.14, where a TypedDict class
-- lost the fields of its bases.

metadata({
	name = "mypy-extensions",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Type system extensions for programs checked with the mypy type checker",
	website = "https://github.com/python/mypy_extensions",
	git = "https://github.com/python/mypy_extensions",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The mypy developers",
		website = "https://www.mypy-lang.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-mypy_extensions", pacman = "python-mypy_extensions", apt = "python3-mypy-extensions" },
	},
	tags = { "python", "library", "typing" },
	sources = {
		{
			url = "https://github.com/python/mypy_extensions/archive/" .. version .. ".tar.gz",
			name = "mypy-extensions-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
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
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "mypy_extensions-" .. version

function prepare()
	sh.run(
		[[
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -d "$SRC" -Np1 -i "$p"
		done
	]],
		{ SRC = src }
	)
end

function build()
	-- (flit_core 4 builds it too; the project asks for an older one.)
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
from mypy_extensions import TypedDict, mypyc_attr, trait
class Point(TypedDict):
    x: int
assert Point(x=1) == {'x': 1}
assert version('mypy_extensions') == VER, version('mypy_extensions')]==]

function test()
	-- Upstream's tests against the staged module (the tree's own copy hidden);
	-- then the module is used.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -P -m unittest discover -s tests -p 'test*.py'
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
