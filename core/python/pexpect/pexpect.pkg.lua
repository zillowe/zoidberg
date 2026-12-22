local version = ZOI.VERSION or "4.9.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"ee7d41123f3c9911050ea2c2dac107568dc43b2d3b0c7557a33212c398ead30f"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Alpine Linux and Arch Linux build the tag).

-- As Arch Linux's python-pexpect: a wheel built from the sdist and
-- installed with installer, with the replwrap part of Fedora's Python
-- 3.13 fix (NO_COLOR for the REPLs it drives, as Arch Linux and Alpine
-- Linux carry it). Upstream's tests need zsh and man-db's REPLs and hang
-- or fail without a real terminal (Alpine Linux deselects a third of
-- them); test() drives programs with the staged package.

metadata({
	name = "pexpect",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Make Python a better tool for controlling and automating other programs",
	website = "https://pexpect.readthedocs.io/",
	git = "https://github.com/pexpect/pexpect",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Noah Spurrier, Thomas Kluyver and Jeff Quast",
		website = "https://github.com/pexpect/pexpect",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pexpect", pacman = "python-pexpect", apt = "python3-pexpect" },
	},
	tags = { "python", "library", "terminal", "automation" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pexpect/pexpect-" .. version .. ".tar.gz",
			sha256 = sha256,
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
			"zoi:@core/python/ptyprocess",
		},
	},
	test = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/python/ptyprocess",
		},
	},
})

local src = "pexpect-" .. version

function prepare()
	sh.run(
		[[
		for p in 0001-replwrap-no-color.patch; do
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p"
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
	zlicense(src .. "/LICENSE")
end

local check = [==[
import pexpect
from pexpect import replwrap
c = pexpect.spawn('sh', ['-c', 'read x; echo got:$x'], encoding='utf-8', timeout=10)
c.sendline('zoi')
c.expect('got:zoi')
c.expect(pexpect.EOF)
b = replwrap.bash()
assert b.run_command('echo $((6 * 7))').strip() == '42']==]

function test()
	-- A shell answers through the staged package, and its replwrap drives
	-- bash.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
