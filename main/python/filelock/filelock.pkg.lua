local version = ZOI.VERSION or "4.7.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed. (Arch Linux is at 4.2.10, from git.)
local sha256 = "e8bd243a446fc6d5b72beaf66ea9c8fe861b9c9282cd22866c41e9899182c076"

-- filelock, a platform-independent file lock for Python, as Arch Linux's
-- python-filelock (built with upstream's python-sbom hatchling backend).
-- CacheControl's file cache locks with it (Inkscape's extension manager).

metadata({
	name = "filelock",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A platform independent file lock",
	website = "https://py-filelock.readthedocs.io/",
	git = "https://github.com/tox-dev/filelock",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Benedikt Schmitt and the tox-dev team",
		website = "https://github.com/tox-dev/filelock",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-filelock", pacman = "python-filelock", apt = "python3-filelock" },
	},
	tags = { "python", "library", "locking" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/f/filelock/filelock-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatch-fancy-pypi-readme",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
					"zoi:@core/python/python-sbom-backend",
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

local src = "filelock-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged package: a lock taken, re-entered, released, and a
	-- second lock on the same file timing out while it is held.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('filelock') == sys.argv[1], version('filelock')
from filelock import FileLock, SoftFileLock, Timeout
a = FileLock('zoi.lock')
with a:
    with a:
        assert a.is_locked and a.lock_counter == 2
    b = SoftFileLock('zoi.soft.lock')
    with b:
        try:
            SoftFileLock('zoi.soft.lock', timeout=0.1).acquire()
        except Timeout:
            pass
        else:
            raise AssertionError('a held lock must time out')
assert not a.is_locked
PY
	]=],
		{ VER = version }
	)
	return true
end
