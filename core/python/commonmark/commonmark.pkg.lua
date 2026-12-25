local version = ZOI.VERSION or "0.9.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "8ceb69af4d68cdc6c7456ae6fe509af6f9f8fd07f74321e46cec1ac4a928967975c6ef78a2babcbbd18a9a368c3b84199e9c4bc68e53f8eb1844ce7c46c7cf7c"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "commonmark",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Python parser for the CommonMark Markdown spec",
	website = "https://github.com/readthedocs/commonmark.py",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The commonmark developers",
		website = "https://github.com/readthedocs/commonmark.py",
	},
	bins = { "cmark-py3" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cmark-py3" },
		hints = { pacman = "python-commonmark" },
	},
	tags = { "python", "library", "markdown", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/commonmark/commonmark-" .. version .. ".tar.gz",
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

local src = "commonmark-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	-- As Arch Linux: cmark is the C reference implementation's command.
	sh.run([[mv "$ROOT/usr/bin/cmark" "$ROOT/usr/bin/cmark-py3"]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, its command renamed cmark-py3, and CommonMark
	-- rendered to HTML.
	sh.run(
		[=[
		test -x "$ROOT/usr/bin/cmark-py3"
		test ! -e "$ROOT/usr/bin/cmark"
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('commonmark') == sys.argv[1], version('commonmark')
import commonmark
assert commonmark.commonmark("*zoi* `berg`") == "<p><em>zoi</em> <code>berg</code></p>\n"
PY
	]=],
		{ VER = version }
	)
	return true
end
