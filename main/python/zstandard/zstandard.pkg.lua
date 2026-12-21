local version = ZOI.VERSION or "0.26.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed.
local sha256 = "f8512a3ab00919f3a0352a02478b342bf33f6e71909a07e68a30a87b16c96471"

-- python-zstandard, Python bindings to the Zstandard compression library,
-- as Arch Linux's python-zstandard: the C backend and the cffi backend,
-- with the zstd sources the release carries (upstream pins the exact zstd
-- version its bindings expose, as Arch Linux builds it). Inkscape's
-- extension manager unpacks extension archives with it. The build skips
-- the version check of its build requirements, as Arch Linux does.

metadata({
	name = "zstandard",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Zstandard bindings for Python",
	website = "https://github.com/indygreg/python-zstandard",
	git = "https://github.com/indygreg/python-zstandard",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gregory Szorc",
		website = "https://github.com/indygreg/python-zstandard",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-zstandard", pacman = "python-zstandard", apt = "python3-zstandard" },
	},
	tags = { "python", "library", "compression", "zstd" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/z/zstandard/zstandard-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/python/cffi",
					"zoi:@core/python/installer",
					"zoi:@core/python/packaging",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/hypothesis",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
		optional = {
			"zoi:@core/python/cffi:the cffi backend",
		},
	},
})

local src = "zstandard-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests against the staged package (C backend), then a
	-- compression round trip and a frame header read.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		ls "$site"/zstandard/backend_c*.so >/dev/null
		rm -rf upstream-tests && mkdir upstream-tests && cp -r "$SRC/tests" upstream-tests/tests
		(cd upstream-tests && PYTHON_ZSTANDARD_IMPORT_POLICY=cext PYTHONPATH="$site" \
			python3 -P -m pytest -q -p no:cacheprovider tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('zstandard') == sys.argv[1], version('zstandard')
import zstandard as zstd
assert zstd.backend == 'cext', zstd.backend
data = b'zoi ' * 1000
frame = zstd.ZstdCompressor(level=10, write_content_size=True).compress(data)
assert zstd.get_frame_parameters(frame).content_size == len(data)
assert zstd.ZstdDecompressor().decompress(frame) == data
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
