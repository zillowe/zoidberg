local version = ZOI.VERSION or "0.7.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"791d8f2e79900627215ce80ce67ee9c79173dbc08297c6219d5058f9b80c5e323b93049e6836a70c4073f43548d22e3cf310f2e9948ef12f96bcaa15b0ddb2f3"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux's python-ptyprocess: a wheel built from the sdist and
-- installed with installer, and upstream's tests (unittest) as Arch Linux
-- runs them. With Alpine Linux's two patches: upstream's flit_core 4
-- metadata (Zoidberg's flit-core is 4.x) and Fedora's removal of
-- unittest.makeSuite (gone in Python 3.13) from a test.

metadata({
	name = "ptyprocess",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Run a subprocess in a pseudo terminal",
	website = "https://github.com/pexpect/ptyprocess",
	git = "https://github.com/pexpect/ptyprocess",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Kluyver",
		website = "https://github.com/pexpect/ptyprocess",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-ptyprocess", pacman = "python-ptyprocess", apt = "python3-ptyprocess" },
	},
	tags = { "python", "library", "terminal" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/ptyprocess/ptyprocess-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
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
	test = {
		required = {
			"zoi:@core/bash",
		},
	},
})

local src = "ptyprocess-" .. version

function prepare()
	sh.run(
		[[
		for p in 0001-flit-core-4.patch 0002-python-3.13-makesuite.patch; do
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p"
		done
		# Some of the sdist's files are dated 1970, which a wheel (a ZIP
		# archive) can't hold.
		find "$SRC" -type f ! -newermt 1980-01-02 -exec touch {} +
	]],
		{ SRC = src }
	)
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from ptyprocess import PtyProcessUnicode
p = PtyProcessUnicode.spawn(['sh', '-c', 'test -t 0 && echo tty'])
assert 'tty' in p.read(), 'not a terminal'
p.wait()]==]

function test()
	-- Upstream's tests against the staged package; then a program runs in
	-- a pseudo terminal.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m unittest discover -v
		cd - >/dev/null
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
