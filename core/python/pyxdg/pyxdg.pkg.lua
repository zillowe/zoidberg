local version = ZOI.VERSION or "0.28"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is Alpine Linux's (py3-xdg 0.28
-- APKBUILD sha512sums). (Arch Linux builds the unsigned git tag; the sdist
-- is the same release.)
local sha512 =
	"ac9dd56d72dab370da8615db6c73502472d122ff2acb1911870aa4b2b409f45d3c00642d13970401dd1000a05f10bcd9b9a7c39cf1f861b446bdf6e4a2f8c5bb"

-- As Arch Linux's python-pyxdg, with the three upstream fixes it
-- cherry-picks (patches/): xdg.Menu for Python 3.14 and 3.15, and the tests
-- for Python 3.12 (imp -> importlib). Upstream's tests run as Alpine Linux
-- runs them, against the hicolor-icon-theme and shared-mime-info data
-- (Arch Linux runs none).

metadata({
	name = "pyxdg",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "Python library to access freedesktop.org standards",
	website = "https://www.freedesktop.org/wiki/Software/pyxdg/",
	git = "https://gitlab.freedesktop.org/xdg/pyxdg",
	license = "LGPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Heinrich Wendel, Thomas Kluyver and the PyXDG contributors",
		website = "https://gitlab.freedesktop.org/xdg/pyxdg",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "freedesktop" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyxdg/pyxdg-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
					-- upstream's tests
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/python/pytest",
					"zoi:@main/shared-mime-info",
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

local src = "pyxdg-" .. version

function prepare()
	sh.run(
		[[
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -d "$SRC" -Np1 -i "$p"
		done
	]],
		{ SRC = src }
	)
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Alpine Linux: the sdist lost a symlink they
	-- use), then the packaged version, the base directory lookup and the
	-- menu rule compiler the patches fix. The tests need the MIME database a
	-- hook builds on installed systems; hooks do not run in the build's.
	-- test_inheritance is left out: it expects text/x-python to be a
	-- text/plain, and shared-mime-info 2.5 makes it a text/x-cython.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		ln -sf png_file "$SRC/test/example/png_symlink"
		mkdir -p mime-data/mime/packages
		cp /usr/share/mime/packages/freedesktop.org.xml mime-data/mime/packages/
		PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database "$PWD/mime-data/mime"
		(
			export XDG_DATA_DIRS="$PWD/mime-data:/usr/local/share:/usr/share"
			cd "$SRC"
			PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider test \
				--deselect test/test_mime.py::MimeTest::test_inheritance
		)
		PYTHONPATH="$site" XDG_DATA_HOME=/zoi/data python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pyxdg') == sys.argv[1], version('pyxdg')
import xdg.BaseDirectory
import xdg.Menu
assert xdg.BaseDirectory.xdg_data_home == "/zoi/data"
rule = xdg.Menu.Rule.fromFilename(xdg.Menu.Rule.TYPE_INCLUDE, "zoi.desktop")
assert rule.code is not None
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
