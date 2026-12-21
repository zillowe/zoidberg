local version = ZOI.VERSION or "1.0.9"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Arch Linux's
-- PKGBUILD (SHA512). Upstream signs nothing.
local sha512 =
	"2c0514b2ead677fd20ed12d340ddd14983dd55bd27a6e0d213995700f8dfe783930e33d6df93e7042584e2205d9fcc9b27fc159c39bc21e79a7934b402b89c4b"

-- The libfuse project's Python bindings for FUSE 2 (PyPI's fuse-python),
-- as Arch Linux's python-fuse: the fuse module and its _fusemodule C
-- extension, built as a wheel against @core/fuse2. bup (@main/bup) mounts
-- its repositories with it (bup fuse). Upstream has no tests that run
-- without a FUSE device; test() imports the staged module.

metadata({
	name = "fuse-python",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings for FUSE",
	website = "https://github.com/libfuse/python-fuse",
	git = "https://github.com/libfuse/python-fuse",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jeff Epler, Csaba Henk and the libfuse project",
		website = "https://github.com/libfuse/python-fuse",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "python-fuse", apt = "python3-fuse" },
	},
	tags = { "python", "library", "fuse", "filesystem" },
	sources = {
		{
			url = "https://github.com/libfuse/python-fuse/archive/v" .. version .. ".tar.gz",
			name = "python-fuse-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fuse2",
					"zoi:@core/gcc",
					"zoi:@core/pkgconf",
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
			"zoi:@core/fuse2",
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "python-fuse-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged module and its C extension load, linked with libfuse 2,
	-- and the package metadata names the version.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		readelf -d "$(ls "$site"/fuseparts/_fuse*.so)" | grep -q 'libfuse\.so\.2'
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('fuse-python') == sys.argv[1], version('fuse-python')
import fuse
fuse.fuse_python_api = (0, 2)
assert issubclass(fuse.Fuse, object)
PY
	]=],
		{ VER = version }
	)
	return true
end
