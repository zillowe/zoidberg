local version = ZOI.VERSION or "3.5.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "fa6f516bd5e69108b495f24431a2a32a3b9ba30adbb9bd06243f7bdbff6b6b601b1e86eefb3080dd3dbb1196439d841bacd484dc381833682b7fcda5aabdcbda"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.
-- Built as pure Python: Arch Linux compiles it with mypyc instead.

metadata({
	name = "charset-normalizer",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "The Real First Universal Charset Detector. Open, modern and actively maintained alternative to Chardet",
	website = "https://github.com/jawah/charset_normalizer",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The charset-normalizer developers",
		website = "https://github.com/jawah/charset_normalizer",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "normalizer" },
		hints = { dnf = "python3-charset-normalizer", pacman = "python-charset-normalizer" },
	},
	tags = { "python", "library", "encoding" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/charset-normalizer/charset_normalizer-" .. version .. ".tar.gz",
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

local src = "charset_normalizer-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and UTF-8 text detected and decoded back.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('charset-normalizer') == sys.argv[1], version('charset-normalizer')
from charset_normalizer import from_bytes
text = "Zoidberg était déjà là, à côté de l'été."
best = from_bytes(text.encode("utf-8")).best()
assert best.encoding == "utf_8", best.encoding
assert str(best) == text
PY
	]=],
		{ VER = version }
	)
	return true
end
