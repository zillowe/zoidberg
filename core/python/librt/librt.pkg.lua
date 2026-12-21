local version = ZOI.VERSION or "0.16.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"2ac956675262de2cadb1f30e7bb573eba83a3d07470df470e2b9fb965465cfc1f6619e12a5fcb83e28948fb468ec3bc8a0b6466cee34f81c881f429769e7bea6"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's APKBUILD
-- (sha512); Arch Linux builds the same release from GitHub's archive.

-- As Arch Linux's python-librt (mypy's runtime library: mypyc's C
-- implementations): a wheel built with setuptools and installed with
-- installer, and upstream's smoke tests.

metadata({
	name = "librt",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Mypyc runtime library with efficient C implementations",
	website = "https://github.com/mypyc/librt",
	git = "https://github.com/mypyc/librt",
	license = "MIT AND PSF-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The mypy developers",
		website = "https://github.com/mypyc",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "python-librt" },
	},
	tags = { "python", "library", "mypy" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/l/librt/librt-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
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
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
	test = {
		required = {
			"zoi:@core/python/mypy-extensions",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "librt-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import librt
assert version('librt') == VER, version('librt')]==]

function test()
	-- Upstream's smoke tests against the staged extension (as Alpine Linux
	-- runs them; the tree's sources kept off the path); then the packaged
	-- version.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -P -m pytest -p no:cacheprovider --import-mode=importlib smoke_tests.py
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
