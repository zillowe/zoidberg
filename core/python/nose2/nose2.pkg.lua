local version = ZOI.VERSION or "0.16.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"0991e3ad18b04c1ecbb909270bfaa37b1bba38e31fd33753cff2d81f485fc8e11e13a0305a84bd76052a90b084b4f2d4b8ca2497015398d7d0232d68a1a26235"
-- GitHub's archive of the 0.16.0 tag; the hash matches Arch Linux's
-- PKGBUILD and Alpine Linux's APKBUILD (sha512). Upstream signs nothing.

-- As Arch Linux's python-nose2 (parameterized's test runner): a wheel built
-- with setuptools and installed with installer, and upstream's tests (as
-- Alpine Linux runs them).

metadata({
	name = "nose2",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "unittest with plugins",
	website = "https://docs.nose2.io/",
	git = "https://github.com/nose-devs/nose2",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jason Pellerin, Stephen Rosen and contributors",
		website = "https://github.com/nose-devs/nose2",
	},
	bins = { "nose2" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-nose2", pacman = "python-nose2", apt = "python3-nose2" },
	},
	tags = { "python", "library", "testing" },
	sources = {
		{
			url = "https://github.com/nose-devs/nose2/archive/refs/tags/" .. version .. ".tar.gz",
			name = "nose2-" .. version .. ".tar.gz",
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
})

local src = "nose2-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (from the tree, as Alpine Linux runs them); then the
	-- staged nose2 runs a test.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -m unittest
		w="$(mktemp -d)"
		printf 'def test_ok():\n    assert 1 + 1 == 2\n' > "$w/test_x.py"
		cd "$w"
		PYTHONDONTWRITEBYTECODE=1 "$ROOT/usr/bin/nose2" -v 2>&1 | grep -F 'OK'
		cd - >/dev/null
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
