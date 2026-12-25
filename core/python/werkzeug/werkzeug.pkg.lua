local version = ZOI.VERSION or "3.1.8"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"78c1a4fe38b5e071defe7003af58bf50c38a5cc8132641c69e9ecaaa6ddba00856919082c239a1f1c8eeb2fe44e2a5d20a769baffc8ce3c110450461517eda87"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's
-- APKBUILD (sha512) for 3.1.8; Arch Linux builds 3.1.9 from git and
-- publishes no hash of an archive.

-- As Arch Linux's python-werkzeug: a wheel built from the sdist and
-- installed with installer. Upstream's tests run without the ones that need
-- pytest plugins Zoidberg does not package (ephemeral-port-reserve,
-- pytest-xprocess: the conftest, the debugger, the development server and
-- the HTTP proxy middleware), as Alpine Linux runs them.

metadata({
	name = "werkzeug",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "The comprehensive WSGI web application library",
	website = "https://werkzeug.palletsprojects.com/",
	git = "https://github.com/pallets/werkzeug",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Pallets team",
		website = "https://palletsprojects.com/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-werkzeug", pacman = "python-werkzeug", apt = "python3-werkzeug" },
	},
	tags = { "python", "library", "web", "wsgi" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/w/werkzeug/werkzeug-" .. version .. ".tar.gz",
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
			"zoi:@core/python/markupsafe",
		},
	},
	test = {
		required = {
			"zoi:@core/python/markupsafe",
			"zoi:@core/python/pytest",
			"zoi:@core/python/requests",
		},
	},
})

local src = "werkzeug-" .. version

function build()
	-- (flit_core 4 builds it too; the project asks for an older one.)
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

local check = [==[
from werkzeug.test import Client
from werkzeug.wrappers import Request, Response

@Request.application
def app(request):
    return Response('hello ' + request.args.get('name', ''))

r = Client(app).get('/?name=parlex')
assert r.status_code == 200 and r.get_data(as_text=True) == 'hello parlex']==]

function test()
	-- Upstream's tests, without those that need the missing plugins (as
	-- Alpine Linux); then a request reaches a WSGI application.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider tests \
			--noconftest \
			--ignore=tests/test_debug.py \
			--ignore=tests/test_serving.py \
			--ignore=tests/middleware/test_http_proxy.py
		cd - >/dev/null
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, CHECK = check }
	)
	return true
end
