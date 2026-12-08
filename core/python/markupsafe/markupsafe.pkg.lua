local version = ZOI.VERSION or "3.0.4"
local sha512 = "032a791bdc82ddb8cb7a24ee767ae87bd996af2a7195c9272bff7affc0bb63ffe664f54c785335d917b2fa23f45c74fd3b41e51ed46c0eef7a44f005070311f1"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "markupsafe",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Safely add untrusted strings to HTML/XML markup",
	website = "https://palletsprojects.com/p/markupsafe/",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The markupsafe developers",
		website = "https://palletsprojects.com/p/markupsafe/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "html", "template" },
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
					"zoi:@core/gcc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "markupsafe-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/m/markupsafe/markupsafe-$VER.tar.gz" \
			-o "markupsafe-$VER.tar.gz"
		echo "$SHA512  markupsafe-$VER.tar.gz" | sha512sum -c -
		tar -xf "markupsafe-$VER.tar.gz"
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
	zlicense("markupsafe-" .. version .. "/LICENSE.txt")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/markupsafe-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import markupsafe._speedups"
	]],
		opts
	)
	return true
end
