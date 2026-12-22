local version = ZOI.VERSION or "0.17.6"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "b8445aeae85fd517a7ded1772592b51358fc9a71963c5d4e9a36fb33e20e1b37ccd6bd6761b19caa370e6be2756c645cfedc02e4404f98479a4ec2792d12b6a1"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "packageurl-python",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A purl aka. Package URL parser and builder",
	website = "https://github.com/package-url/packageurl-python",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The packageurl-python developers",
		website = "https://github.com/package-url/packageurl-python",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "purl", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/packageurl-python/packageurl_python-" .. version .. ".tar.gz",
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

local src = "packageurl_python-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/mit.LICENSE")
end

function test()
	-- The packaged version, and a package URL (purl) parsed and rebuilt.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('packageurl-python') == sys.argv[1], version('packageurl-python')
from packageurl import PackageURL
p = PackageURL.from_string("pkg:pypi/requests@2.34.2?arch=any")
assert (p.type, p.name, p.version, p.qualifiers) == ("pypi", "requests", "2.34.2", {"arch": "any"})
assert PackageURL(type="generic", namespace="zoi", name="berg", version="1.0").to_string() == "pkg:generic/zoi/berg@1.0"
PY
	]=],
		{ VER = version }
	)
	return true
end
