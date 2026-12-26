local version = ZOI.VERSION or "3.3.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's sdist on PyPI; the hash matches Fedora's sources file
-- (sha512). Upstream signs nothing (Arch Linux builds the git tag).
local sha512 =
	"b9d70697623415314d1ba145d02e8b6e37da19ad04efca5fd114c814cce9f12d0899751ec620efc6ada347754a28075ad351e81db3cf0165c4f3aad5b5ee5086"

-- PyEnchant, the Python bindings for the Enchant spell checking library
-- (@main/enchant, loaded with ctypes), as Arch Linux's python-pyenchant
-- and Fedora's python3-enchant. ibus-typing-booster (@main/ibus-typing-
-- booster) looks words up in the Hunspell dictionaries through it.
-- The sdist has no tests (Fedora checks the import); test() checks
-- words against the US English Hunspell dictionary. The Sphinx website
-- (Arch Linux's python-pyenchant-docs) is not built.

metadata({
	name = "pyenchant",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python bindings for the Enchant spellchecker",
	website = "https://pyenchant.github.io/pyenchant/",
	git = "https://github.com/pyenchant/pyenchant",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ryan Kelly, Dimitri Merejkowsky and the PyEnchant contributors",
		website = "https://github.com/pyenchant/pyenchant",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-enchant", pacman = "python-pyenchant", apt = "python3-enchant" },
	},
	tags = { "python", "library", "spelling" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyenchant/pyenchant-" .. version .. ".tar.gz",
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
					-- test(): a spell check with a Hunspell dictionary.
					"zoi:@main/enchant",
					"zoi:@main/enchant:hunspell",
					"zoi:@main/hunspell-en",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/enchant",
		},
		optional = {
			"zoi:@main/enchant:hunspell: Hunspell dictionaries",
		},
	},
})

local src = "pyenchant-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version, and words checked against en_US with the
	-- system's libenchant.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		# It finds the library in ldconfig's cache, which a build does not have.
		export PYENCHANT_LIBRARY_PATH=/usr/lib/libenchant-2.so.2
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pyenchant') == sys.argv[1], version('pyenchant')
import enchant
assert enchant.dict_exists('en_US'), enchant.list_languages()
d = enchant.Dict('en_US')
assert d.check('hello') and not d.check('helo')
assert 'hello' in d.suggest('helo')
PY
	]=],
		{ VER = version }
	)
	return true
end
