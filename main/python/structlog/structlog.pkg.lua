local version = ZOI.VERSION or "26.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"6f42b33f10fc38cc31c331c8a6bbbd4e868712976e9aa9b2bdbae95f43cc46beffa63b0957cf333e0401500dbcc9e27422f68517941784ccd209540465aceca2"
-- GitHub's archive of the 26.1.0 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same tag from git (checking its
-- SSH signature).

-- As Arch Linux's python-structlog (libei's Python tests log with it): a
-- wheel built with hatchling (hatch-vcs told the version) and installed
-- with installer. Upstream's tests need freezegun, simplejson and
-- time-machine, not packaged; test() renders events with the staged module.

metadata({
	name = "structlog",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Structured Logging for Python",
	website = "https://www.structlog.org/",
	git = "https://github.com/hynek/structlog",
	license = "MIT OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hynek Schlawack",
		website = "https://hynek.me/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-structlog", pacman = "python-structlog", apt = "python3-structlog" },
	},
	tags = { "python", "library", "logging" },
	sources = {
		{
			url = "https://github.com/hynek/structlog/archive/refs/tags/" .. version .. ".tar.gz",
			name = "structlog-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/python/hatch-fancy-pypi-readme",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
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

local src = "structlog-" .. version

function build()
	sh.run(
		[[
		export SETUPTOOLS_SCM_PRETEND_VERSION="$VER"
		cd "$SRC" && python -m build --wheel --no-isolation
	]],
		{ SRC = src, VER = version }
	)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE-MIT")
	zlicense(src .. "/LICENSE-APACHE")
end

local check = [==[
import json
from importlib.metadata import version
import structlog
structlog.configure(
    processors=[structlog.processors.add_log_level, structlog.processors.KeyValueRenderer(key_order=['event'])],
    logger_factory=structlog.ReturnLoggerFactory(),
)
assert structlog.get_logger().bind(a=1).info('hi') == "event='hi' a=1 level='info'"
structlog.configure(processors=[structlog.processors.JSONRenderer(sort_keys=True)])
assert json.loads(structlog.get_logger().warning('w', n=2)) == {'event': 'w', 'n': 2}
assert version('structlog') == VER, version('structlog')]==]

function test()
	-- The staged module renders events as key-value pairs and as JSON.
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
