local version = ZOI.VERSION or "3.5.3"
local sha512 = "fa6f516bd5e69108b495f24431a2a32a3b9ba30adbb9bd06243f7bdbff6b6b601b1e86eefb3080dd3dbb1196439d841bacd484dc381833682b7fcda5aabdcbda"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.
-- Built as pure Python: Arch Linux compiles it with mypyc instead.

metadata({
	name = "charset-normalizer",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "The Real First Universal Charset Detector. Open, modern and actively maintained alternative to Chardet",
	website = "https://github.com/jawah/charset_normalizer",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The charset-normalizer developers",
		website = "https://github.com/jawah/charset_normalizer",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "normalizer" },
		hints = { dnf = "python3-charset-normalizer", pacman = "python-charset-normalizer" },
	},
	tags = { "python", "library", "encoding" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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
			"zoi:@core/python",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "charset_normalizer-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/c/charset-normalizer/charset_normalizer-$VER.tar.gz" \
			-o "charset_normalizer-$VER.tar.gz"
		echo "$SHA512  charset_normalizer-$VER.tar.gz" | sha512sum -c -
		tar -xf "charset_normalizer-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		python -m build --wheel --no-isolation --skip-dependency-check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("charset_normalizer-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/charset_normalizer-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import charset_normalizer"
	]],
		opts
	)
	return true
end
