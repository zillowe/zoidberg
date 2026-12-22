local version = ZOI.VERSION or "3.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "5c80d7f77706dca775cc85d7b0492e4e96385dade2103052cf06cf6ab105b855"

-- Error messages with causes and hints, rendered with rich: what
-- sphinx-theme-builder 0.3 reports its errors with (not packaged by Arch
-- Linux, which keeps sphinx-theme-builder 0.2; Fedora packages it). A wheel
-- built with flit-core. Upstream's tests need pytest plugins not packaged;
-- test() renders an error.

metadata({
	name = "diagnostic",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Present errors that contain causes better understand what happened",
	website = "https://diagnostic.readthedocs.io/",
	git = "https://github.com/pradyunsg/diagnostic",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pradyun Gedam",
		website = "https://github.com/pradyunsg",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "python3-diagnostic",
		},
	},
	tags = { "python", "library", "cli", "errors" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/d/diagnostic/diagnostic-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/docutils",
			"zoi:@core/python/markdown-it-py",
			"zoi:@main/python/rich",
		},
	},
	test = {
		required = {
			"zoi:@core/python/docutils",
			"zoi:@core/python/markdown-it-py",
			"zoi:@main/python/rich",
		},
	},
})

local src = "diagnostic-" .. version

function build()
	-- Its flit_core <4 pin is stricter than needed (we have 4).
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('diagnostic') == sys.argv[1], version('diagnostic')
import diagnostic
from diagnostic import DiagnosticError, DiagnosticStyle
assert diagnostic.__version__ == sys.argv[1]
assert issubclass(DiagnosticError, Exception)
PY
	]=],
		{ VER = version }
	)
	return true
end
