local version = ZOI.VERSION or "24.11.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"87d3480dbb083c1d736222511a8cf380012a8176c2456d01ef483242abbbcf8c"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist. (Alpine Linux is at 24.7.2; Arch Linux builds the git tag.)

-- As Arch Linux's python-incremental (Twisted's version manager): a wheel
-- built with hatchling and installed with installer.
--
-- Upstream's tests run under Twisted's trial, and Twisted needs this
-- package to build, so test() checks the staged module and program.

metadata({
	name = "incremental",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A CalVer version manager that supports the future",
	website = "https://github.com/twisted/incremental",
	git = "https://github.com/twisted/incremental",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Twisted Matrix Laboratories",
		website = "https://twisted.org/",
	},
	bins = { "incremental" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-incremental", pacman = "python-incremental", apt = "python3-incremental" },
	},
	tags = { "python", "library", "versioning" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/i/incremental/incremental-" .. version .. ".tar.gz",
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
			"zoi:@core/python/packaging",
		},
	},
})

local src = "incremental-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
from incremental import Version
v = Version('demo', 24, 11, 0)
assert v.public() == '24.11.0', v.public()
assert Version('demo', 24, 11, 0, release_candidate=1) < v
assert version('incremental') == VER, version('incremental')]==]

function test()
	-- The staged module compares versions; its program runs.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		"$ROOT/usr/bin/incremental" --help >/dev/null
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
