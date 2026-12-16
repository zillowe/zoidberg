local version = ZOI.VERSION or "26.3.1"
local sha512 = "1e87b250567ed978b6c44de4908c8ad2e7672bd9c3dc3ecaf98f222b44631e8dc3c88c4546d49cbfee9b368cedd7bd2eae3098a7c523f0f8ab4b164085098b71"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 (Gentoo and Arch Linux build the GitHub tarball instead).

-- Zoidberg's Python is built without ensurepip, so this is where pip comes
-- from. Its dependencies stay vendored (src/pip/_vendor), as upstream ships
-- them and Arch Linux keeps them.
metadata({
	name = "pip",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "The PyPA recommended tool for installing Python packages",
	website = "https://pip.pypa.io/",
	-- pip is MIT; the vendored libraries keep their own licenses (MIT,
	-- BSD, Apache-2.0, MPL-2.0 for certifi), shipped in its dist-info.
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pip developers",
		website = "https://github.com/pypa/pip",
	},
	bins = { "pip", "pip3" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pip3" },
		hints = { dnf = "python3-pip", pacman = "python-pip" },
	},
	tags = { "python", "cli", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pip/pip-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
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
					"zoi:@core/python/flit-core",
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
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "pip-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "pip-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("pip-" .. version .. "/LICENSE.txt")
end

-- A smoke test of the staged pip (its test suite needs network access and
-- many test-only modules), run the way QEMU's configure uses it.
function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/pip-"$VER".dist-info/METADATA
		test -x "$ROOT/usr/bin/pip"
		test -x "$ROOT/usr/bin/pip3"
		PYTHONPATH="$(echo "$ROOT"/usr/lib/python3*/site-packages)"
		export PYTHONPATH
		python -m pip --version | grep -F "pip $VER "
		python -m pip list --disable-pip-version-check >/dev/null
	]],
		opts
	)
	return true
end
