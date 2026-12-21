local version = ZOI.VERSION or "2.6.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"daeda7344bd9397c32febbc179e12fc5253ff025f3a56c3d63495a2c6551ebea23f9ea990f89ddf2666e7839a5f4e2dc78d3997970918a0dfa654d101b9464bb"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's APKBUILD
-- (sha512). Its sha256 is the one Arch Linux's PKGBUILD has for GitHub's
-- archive of the same release's tree.

-- As Arch Linux's python-legacy-cgi (the cgi and cgitb modules removed in
-- Python 3.13; AppArmor's crash reports use cgitb): a wheel built with
-- hatchling and installed with installer, and upstream's tests.

metadata({
	name = "legacy-cgi",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Fork of the standard library cgi and cgitb modules removed in Python 3.13",
	website = "https://github.com/jackrosenthal/legacy-cgi",
	git = "https://github.com/jackrosenthal/legacy-cgi",
	license = "PSF-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jack Rosenthal",
		website = "https://github.com/jackrosenthal",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-legacy-cgi", pacman = "python-legacy-cgi", apt = "python3-legacy-cgi" },
	},
	tags = { "python", "library", "web" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/l/legacy_cgi/legacy_cgi-" .. version .. ".tar.gz",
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
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "legacy_cgi-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import cgi, cgitb
assert cgi.parse_header('text/html; charset=utf-8') == ('text/html', {'charset': 'utf-8'})
try:
    1 / 0
except ZeroDivisionError:
    import sys
    assert 'ZeroDivisionError' in cgitb.text(sys.exc_info())
assert version('legacy-cgi') == VER, version('legacy-cgi')]==]

function test()
	-- Upstream's tests against the staged modules (the tree's copies kept off
	-- the path); then cgi parses a header and cgitb formats a traceback.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -P -m pytest -p no:cacheprovider --import-mode=importlib tests
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
