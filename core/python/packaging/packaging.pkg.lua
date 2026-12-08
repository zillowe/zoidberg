local version = ZOI.VERSION or "26.4"
local sha512 = "563375fad8898080ac1afec4b9deede5bc822892101ba7029781220e0b103cce61fadc359561a0d79689aed464ca3777a7164e2459107cd54401974e29a2d411"
-- Upstream does not sign releases. This is GitHub's archive of the 26.4
-- tag, as Arch Linux uses it, pinned by the hash in Arch Linux's PKGBUILD.

metadata({
	name = "packaging",
	repo = "core/python",
	version = version,
	revision = "2",
	-- Moved from @core/python-packaging.
	replaces = { "@core/python-packaging<=26.4" },
	description = "Core utilities for Python packages",
	website = "https://packaging.pypa.io",
	git = "https://github.com/pypa/packaging",
	license = "Apache-2.0 OR BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Python Packaging Authority",
		website = "https://github.com/pypa/packaging",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "packaging" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/pypa/packaging/archive/$VER/python-packaging-$VER.tar.gz" \
			-o "python-packaging-$VER.tar.gz"
		echo "$SHA512  python-packaging-$VER.tar.gz" | sha512sum -c -
		tar -xf "python-packaging-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux: a wheel built with the system's flit-core.
	cmd(
		[[
		cd "packaging-$VER"
		python -m build --wheel --no-isolation --skip-dependency-check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "packaging-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	local src = "packaging-" .. version
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE.APACHE")
	zlicense(src .. "/LICENSE.BSD")
end

function test()
	cmd(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python -c \
			"from packaging.version import Version; print(Version('$VER'))"
	]],
		opts
	)
	return true
end
