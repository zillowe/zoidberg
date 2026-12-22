local version = ZOI.VERSION or "1.48.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset), pinned by the sha512
-- Arch Linux's PKGBUILD and Fedora's `sources` publish, and checked against
-- its signature with the key Arch Linux lists (Christoph Reiter).
local sha512 = "ce19c5752b8d5b5c92de082df9d78c2aae6d1b4b54694416fbc92b6460776b409d1eab0296018f88759bf642b8994c8b0cd67e068afad8193354069b37e29a90"
local signing_keys = { "0EBF782C5D53F7E5FB02A66746BD761F7A49B0EC" }

-- Mutagen, the audio metadata reader and writer, built as Arch Linux's
-- python-mutagen: the module and its commands (mid3v2, mutagen-inspect,
-- ...). yt-dlp (@main/yt-dlp) embeds thumbnails and metadata with it.
-- Upstream's tests run in test(), as Arch's check(), without the code
-- style checks (tests/quality: pycodestyle and pyflakes are not packaged).

metadata({
	name = "mutagen",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python module for reading and writing audio metadata tags",
	website = "https://mutagen.readthedocs.io/",
	git = "https://github.com/quodlibet/mutagen",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Joe Wreschnig, Michael Urman, Christoph Reiter and the Mutagen contributors",
		website = "https://github.com/quodlibet/mutagen",
	},
	bins = { "mid3cp", "mid3iconv", "mid3v2", "moggsplit", "mutagen-inspect", "mutagen-pony" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		hints = { dnf = "python3-mutagen", pacman = "python-mutagen", apt = "python3-mutagen" },
	},
	tags = { "python", "library", "audio", "metadata", "tags" },
	sources = {
		{
			url = "https://github.com/quodlibet/mutagen/releases/download/release-"
				.. version
				.. "/mutagen-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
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
	test = {
		required = {
			"zoi:@core/python/hypothesis",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "mutagen-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README.rst")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (Arch Linux's check()) against the staged package,
	-- then a tag written and read back with the staged module and commands.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider --ignore tests/quality tests)
		w="$(mktemp -d "$PWD/mutagen-test.XXXXXX")"
		PYTHONPATH="$site" python3 -P - "$VER" "$w/t.mp3" <<'PY'
import sys
from importlib.metadata import version
assert version('mutagen') == sys.argv[1], version('mutagen')
from mutagen.id3 import ID3, TIT2
tags = ID3()
tags.add(TIT2(encoding=3, text='zoidberg'))
tags.save(sys.argv[2])
assert str(ID3(sys.argv[2])['TIT2']) == 'zoidberg'
PY
		PYTHONPATH="$site" "$ROOT/usr/bin/mid3v2" -l "$w/t.mp3" | grep -q 'TIT2=zoidberg'
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
