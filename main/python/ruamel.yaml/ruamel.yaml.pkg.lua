local version = ZOI.VERSION or "0.19.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash matches Arch Linux's sha512sums.
local sha512 =
	"726e9348b36bf78cf80c72154d1652ef6f128bcb28b53a3814543a7568e9d079d35be191608691bf6fddc98996cf621b8e77b118510627806aab20b029bfe718"

-- The Python implementation alone: since 0.19 the C one (ruamel.yaml.clib)
-- is an extra, which only makes the plain (not round-trip) loaders faster.
-- The sdist has no tests; test() makes the round trip the library is for.

metadata({
	name = "ruamel.yaml",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "YAML 1.2 parser and emitter that keeps comments, flow style and key order",
	website = "https://yaml.dev/doc/ruamel.yaml",
	git = "https://sourceforge.net/p/ruamel-yaml/code/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anthon van der Neut",
		website = "https://yaml.dev/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "yaml" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/r/ruamel.yaml/ruamel_yaml-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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
			"zoi:@core/python",
		},
	},
})

local src = "ruamel.yaml-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import io
import sys
from importlib.metadata import version

assert version("ruamel.yaml") == sys.argv[1], version("ruamel.yaml")
from ruamel.yaml import YAML

text = "# a comment\nzoi: berg  # another\nlist: [1, 2]\n"
yaml = YAML()
data = yaml.load(text)
assert data["zoi"] == "berg" and data["list"] == [1, 2], data
data["list"].append(3)
out = io.StringIO()
yaml.dump(data, out)
assert out.getvalue() == text.replace("[1, 2]", "[1, 2, 3]"), out.getvalue()
PY
	]=],
		{ VER = version }
	)
	return true
end
