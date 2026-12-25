local version = ZOI.VERSION or "6.6.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"1e33a35c0c4add27f741305ba03a8730db5d15d2198c7bb85101843822bd1595"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist. (Alpine Linux is at 6.6; Arch Linux builds the git tag.)

-- As Arch Linux's python-tornado (bup's web interface serves with it): a
-- wheel (with its C speedups) built with setuptools and installed with
-- installer, and upstream's test suite run against it (as Arch Linux's
-- check(); the pycurl and Twisted tests skip themselves without pycurl).

metadata({
	name = "tornado",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python web framework and asynchronous networking library",
	website = "https://www.tornadoweb.org/",
	git = "https://github.com/tornadoweb/tornado",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Tornado Authors",
		website = "https://github.com/tornadoweb/tornado",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-tornado", pacman = "python-tornado", apt = "python3-tornado" },
	},
	tags = { "python", "library", "web", "async" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/t/tornado/tornado-" .. version .. ".tar.gz",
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
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
	test = {
		required = {
			"zoi:@core/python/twisted",
		},
	},
})

local src = "tornado-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import tornado, tornado.speedups
assert tornado.version == VER and version('tornado') == VER]==]

function test()
	-- Upstream's test suite against the staged package (from a scratch
	-- directory, without writing bytecode into it); then the C speedups load.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		w="$(mktemp -d)"
		cd "$w"
		PYTHONDONTWRITEBYTECODE=1 python3 -m tornado.test.runtests
		cd - >/dev/null
		rm -rf "$w"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
