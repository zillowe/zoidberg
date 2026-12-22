local version = ZOI.VERSION or "5.2.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"edf856486e5f8889d676be1eb2c60cd791f4f25057b6b94b54555904133371b3753709b2ab37d032dbbfed7e7106d05c1c24a2c274f378802025495f4352ac12"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's APKBUILD
-- (sha512). (Arch Linux's python-mock is at 3.0.5.)

-- The rolling backport of unittest.mock (parameterized's tests use it),
-- built as Alpine Linux's py3-mock (Arch Linux's python-mock is years
-- behind): a wheel built with setuptools and installed with installer, and
-- upstream's tests without the one that checks unittest internals (as
-- Alpine Linux).

metadata({
	name = "mock",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Rolling backport of unittest.mock for all Pythons",
	website = "https://mock.readthedocs.io/",
	git = "https://github.com/testing-cabal/mock",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Testing Cabal",
		website = "https://github.com/testing-cabal",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-mock", pacman = "python-mock", apt = "python3-mock" },
	},
	tags = { "python", "library", "testing" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/m/mock/mock-" .. version .. ".tar.gz",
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
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "mock-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's tests, which are only in its sources, next to a copy of the
	-- staged package (they import themselves as mock.tests).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		w="$(mktemp -d)"
		cp -r "$site/mock" "$w/"
		cp -r "$SRC/mock/tests" "$w/mock/"
		cp "$SRC/setup.cfg" "$w/"
		cd "$w"
		PYTHONPATH="$w" python3 -P -m pytest -p no:cacheprovider mock/tests \
			-k 'not test_bool_not_called'
		cd - >/dev/null
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
