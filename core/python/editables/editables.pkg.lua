local version = ZOI.VERSION or "0.6"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "9852fa7ab154b8f24572814b79ad2425edca2c5a54307e446674c33366f405c588af5a7c87344513912e7c707c5ecafc415f3b70c3b61eca39ba8fa53524d742"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "editables",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Editable installations",
	website = "https://github.com/pfmoore/editables",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The editables developers",
		website = "https://github.com/pfmoore/editables",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/e/editables/editables-" .. version .. ".tar.gz",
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
					"zoi:@core/python/flit-core",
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

local src = "editables-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version, and the files of an editable install mapping a
	-- package to its source directory.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('editables') == sys.argv[1], version('editables')
import os, tempfile
from editables import EditableProject
d = tempfile.mkdtemp()
os.makedirs(os.path.join(d, "zoitest"))
open(os.path.join(d, "zoitest", "__init__.py"), "w").close()
p = EditableProject("zoitest", d)
p.map("zoitest", "zoitest")
files = dict(p.files())
assert any(name.endswith(".pth") for name in files), list(files)
assert any(os.path.join(d, "zoitest") in content for content in files.values())
PY
	]=],
		{ VER = version }
	)
	return true
end
