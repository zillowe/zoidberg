local version = ZOI.VERSION or "7.7.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed. (Arch Linux is at 6.0.0.post1, from
-- git.)
local sha256 = "0ba38a05201b0abf7570c12d8af45c30b2af835bd5cc52bfc7105082eda82c1e"

-- chardet, the universal character encoding detector, as Arch Linux's
-- python-chardet (and its chardetect program). Inkscape's extensions
-- guess the encoding of imported text files with it.

metadata({
	name = "chardet",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Universal character encoding detector",
	website = "https://github.com/chardet/chardet",
	git = "https://github.com/chardet/chardet",
	license = "0BSD",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mark Pilgrim, Dan Blanchard and the chardet contributors",
		website = "https://github.com/chardet/chardet",
	},
	bins = { "chardetect" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-chardet", pacman = "python-chardet", apt = "python3-chardet" },
	},
	tags = { "python", "library", "encoding", "cli" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/chardet/chardet-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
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

local src = "chardet-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged package detects UTF-8 and a legacy Cyrillic encoding, and
	-- chardetect reports a file's encoding.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('chardet') == sys.argv[1], version('chardet')
import chardet
r = chardet.detect('Zoi — ünïcödé text, naïve café'.encode('utf-8'))
assert r['encoding'].lower().replace('_', '-') in ('utf-8', 'utf-8-sig'), r
text = 'Пример текста на русском языке для определения кодировки. ' * 20
r = chardet.detect(text.encode('windows-1251'))
assert r['encoding'] and r['encoding'].lower() in ('windows-1251', 'cp1251'), r
PY
		printf 'plain ascii text\n' > a.txt
		PYTHONPATH="$site" "$ROOT/usr/bin/chardetect" a.txt | grep -qi 'ascii'
	]=],
		{ VER = version }
	)
	return true
end
