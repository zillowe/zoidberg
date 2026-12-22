local version = ZOI.VERSION or "10.3.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "e78e0563aec6b9ae5b1f445cee5515c4db85d9533d720d04a68edb3d1f0399c79ccefff0338a026ca0fb4bc6d4a57d7e22074a4560c875a64ec67f0369f527a0"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "setuptools-scm",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "The blessed package to manage your versions by scm tags",
	website = "https://github.com/pypa/setuptools-scm",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The setuptools-scm developers",
		website = "https://github.com/pypa/setuptools-scm",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "setuptools-scm" },
		hints = { dnf = "python3-setuptools_scm", pacman = "python-setuptools-scm" },
	},
	tags = { "python", "library", "build-tool", "version" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/setuptools-scm/setuptools_scm-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/typing-extensions",
					"zoi:@core/python/vcs-versioning",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/setuptools",
			"zoi:@core/python/vcs-versioning",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/packaging",
		},
	},
})

local src = "setuptools_scm-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and the version it reports for a project, here
	-- from the pretend-version override (no repository is needed).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('setuptools-scm') == sys.argv[1], version('setuptools-scm')
import os, tempfile
os.environ["SETUPTOOLS_SCM_PRETEND_VERSION"] = "1.36.1"
from setuptools_scm import get_version
assert get_version(root=tempfile.mkdtemp()) == "1.36.1"
PY
	]=],
		{ VER = version }
	)
	return true
end
