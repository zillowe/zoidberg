local version = ZOI.VERSION or "0.1.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "9162ae2d9d4f761e03bdbba3e8720a36d87f4998f79fcf8f71a3747b0fdfd7bc4f25446f6c8002ed1bdcadebfcce0ce5efcd932fe5c9184bf1b26d3959306c23"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "mdurl",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Markdown URL utilities",
	website = "https://github.com/executablebooks/mdurl",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The mdurl developers",
		website = "https://github.com/executablebooks/mdurl",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "markdown", "uri" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/mdurl/mdurl-" .. version .. ".tar.gz",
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

local src = "mdurl-" .. version

function build()
	-- The sdist's files are dated 1970, which a wheel (a zip) can't hold.
	sh.run([[find "$SRC" -exec touch -d 2022-08-14 {} +]], { SRC = src })
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a URL parsed, encoded and decoded.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('mdurl') == sys.argv[1], version('mdurl')
import mdurl
u = mdurl.parse("https://example.com:8080/a b?x=1#frag")
assert (u.protocol, u.hostname, u.port, u.hash) == ("https:", "example.com", "8080", "#frag"), u
assert mdurl.encode("/a b/ü") == "/a%20b/%C3%BC"
assert mdurl.decode("/a%20b") == "/a b"
PY
	]=],
		{ VER = version }
	)
	return true
end
