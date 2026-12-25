local version = ZOI.VERSION or "4.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"5c7790b5e86f4cc3d128558cdf061576758b3c1478bbef597f3742a334026400"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist. (Arch Linux builds the git tag.)

-- As Arch Linux's python-railroad-diagrams (pyparsing draws its grammar
-- diagrams with it): a wheel built with setuptools and installed with
-- installer. test() draws a diagram as SVG and as text with the staged
-- module.

metadata({
	name = "railroad-diagrams",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Generate SVG and Unicode/ASCII text railroad syntax diagrams",
	website = "https://github.com/tabatkins/railroad-diagrams",
	git = "https://github.com/tabatkins/railroad-diagrams",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tab Atkins Jr.",
		website = "https://github.com/tabatkins",
	},
	bins = { "railroad-diagrams" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "python-railroad-diagrams", apt = "python3-railroad-diagrams" },
	},
	tags = { "python", "library", "diagrams", "svg" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/r/railroad-diagrams/railroad_diagrams-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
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
			"zoi:@main/python/kdl-py",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@main/python/kdl-py",
		},
	},
})

local src = "railroad_diagrams-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
import io
from importlib.metadata import version
import railroad
d = railroad.Diagram(railroad.Sequence('a', railroad.Choice(0, 'b', 'c')))
out = io.StringIO()
d.writeSvg(out.write)
assert '<svg' in out.getvalue() and '>b<' in out.getvalue()
out = io.StringIO()
d.writeText(out.write)
assert 'b' in out.getvalue()
assert version('railroad-diagrams') == VER, version('railroad-diagrams')]==]

function test()
	-- The staged module draws a diagram as SVG and as text.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
