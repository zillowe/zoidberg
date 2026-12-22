local version = ZOI.VERSION or "21.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"9e0e9273dde1b0a41329a74fbb26c4f327b87f387ee64b9a2ab641ca5cc8b9ea0516884415e9adf1d4880ae9c053a5cba2c550fc508bb56fddb44a543d5da860"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's APKBUILD
-- (sha512).

-- As Arch Linux's python-hyperlink (Twisted's URL type): a wheel built with
-- setuptools and installed with installer, and upstream's tests (shipped
-- inside the package) run against it.

metadata({
	name = "hyperlink",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A featureful, immutable, and correct URL for Python",
	website = "https://github.com/python-hyper/hyperlink",
	git = "https://github.com/python-hyper/hyperlink",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mahmoud Hashemi and Glyph Lefkowitz",
		website = "https://github.com/python-hyper/hyperlink",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-hyperlink", pacman = "python-hyperlink", apt = "python3-hyperlink" },
	},
	tags = { "python", "library", "url" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/h/hyperlink/hyperlink-" .. version .. ".tar.gz",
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
			"zoi:@core/python",
			"zoi:@core/python/idna",
		},
	},
	test = {
		required = {
			"zoi:@core/python/idna",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "hyperlink-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
from hyperlink import URL
u = URL.from_text('http://example.com/a/b?x=1#f').child('c')
assert u.to_text() == 'http://example.com/a/b/c?x=1#f', u.to_text()
assert version('hyperlink') == VER, version('hyperlink')]==]

function test()
	-- Upstream's tests, imported from the staged package (as Arch Linux runs
	-- them), without writing bytecode into it; then a URL is built.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -P -m pytest -p no:cacheprovider --pyargs hyperlink.test
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
