local version = ZOI.VERSION or "0.9.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's PKGBUILD and
-- Gentoo's Manifest (SHA512), and the tarball is checked against its
-- signature, made with the key Arch Linux lists (Iustin Pop's).
local sha512 =
	"df730b02acfa8c2c2686cead969bb75dd30c8c1d4e902fefc6fd020bb4c023e7dc8e81b0c20905ace180ae7aaf3742355c1fd010020e24264c3c3c83cef6a47f"
local signing_keys = { "CB94E3AA3B1755D61EBB19A5F66E3E419F84F4DE" }

-- pyxattr, a C extension for Linux extended attributes, as Arch Linux's
-- python-pyxattr: built as a wheel, with upstream's pytest suite run in
-- test() (as Arch Linux's check()). bup (@main/bup) saves and restores
-- extended attributes with it.

metadata({
	name = "pyxattr",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A Python extension module that allows you to manipulate the extended attributes",
	website = "https://pyxattr.k1024.org/",
	git = "https://github.com/iustin/pyxattr",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Iustin Pop",
		website = "https://pyxattr.k1024.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pyxattr", pacman = "python-pyxattr", apt = "python3-pyxattr" },
	},
	tags = { "python", "library", "xattr", "filesystem" },
	sources = {
		{
			url = "https://pyxattr.k1024.org/downloads/pyxattr-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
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
			"zoi:@core/python/pytest",
		},
	},
})

local src = "pyxattr-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests against the staged module (they skip what the
	-- build directory's file system does not support), then the package
	-- metadata.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONPATH="$site" python3 -m pytest -q tests)
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pyxattr') == sys.argv[1], version('pyxattr')
import xattr
assert xattr.XATTR_CREATE
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
