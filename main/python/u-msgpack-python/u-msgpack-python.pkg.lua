local version = ZOI.VERSION or "2.9.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"3f632940c2db108d71210795463e249b47e89a08eec0d54a5cdc1a202505ede9"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist. (Arch Linux builds the git tag.)

-- As Arch Linux's python-u-msgpack (a pure-Python MessagePack codec;
-- pytest-expect stores its expectations with it): a wheel built with
-- setuptools and installed with installer. test() round-trips values
-- through the staged module.

metadata({
	name = "u-msgpack-python",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "A portable, lightweight MessagePack serializer and deserializer written in pure Python",
	website = "https://github.com/vsergeev/u-msgpack-python",
	git = "https://github.com/vsergeev/u-msgpack-python",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vanya Sergeev",
		website = "https://github.com/vsergeev",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-u-msgpack-python", pacman = "python-u-msgpack", apt = "python3-u-msgpack" },
	},
	tags = { "python", "library", "serialization" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/u/u-msgpack-python/u_msgpack_python-" .. version .. ".tar.gz",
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

local src = "u_msgpack_python-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import umsgpack
v = {'a': [1, 2.5, b'x', None, True], 'b': 'text'}
assert umsgpack.unpackb(umsgpack.packb(v)) == v
assert umsgpack.packb(1) == b'\x01'
assert version('u-msgpack-python') == VER, version('u-msgpack-python')]==]

function test()
	-- Values round-trip through the staged module.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
