local version = ZOI.VERSION or "1.17.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "fcfa58b03877ac3ac00a4f85b5fea4fecb2a010244451aa95013637a0aa21529f3dcfe25c0a07c72da46da1fa12bc0c16b6c641c40c6ab2133e5b5cbb5a71e4b"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest.
-- (Arch Linux builds the unsigned git tag; the sdist is the same release.)

metadata({
	name = "six",
	repo = "core/python",
	version = version,
	revision = "2",
	-- Moved from @core/python-six.
	replaces = { "@core/python-six<=1.17.0" },
	description = "Python 2 and 3 compatibility utilities",
	website = "https://github.com/benjaminp/six",
	git = "https://github.com/benjaminp/six",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Benjamin Peterson",
		website = "https://github.com/benjaminp/six",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "compatibility" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/six/six-" .. version .. ".tar.gz",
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

local src = "six-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and its compatibility helpers and moved modules.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('six') == sys.argv[1], version('six')
import six
from six.moves.urllib.parse import quote
assert six.PY3
assert quote("a b") == "a%20b"
assert six.ensure_str(b"zoi") == "zoi" and six.ensure_binary("zoi") == b"zoi"
PY
	]=],
		{ VER = version }
	)
	return true
end
