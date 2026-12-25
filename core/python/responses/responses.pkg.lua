local version = ZOI.VERSION or "0.26.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"b0c11ca8131b8b227b8d5108e6ed39772222bd5aab030ed430e8f99057c4c409"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Alpine Linux and Arch Linux build the tag).

-- As Arch Linux's python-responses: a wheel built from the sdist and
-- installed with installer, and upstream's tests (with pytest-asyncio,
-- pytest-httpserver and tomli-w, as Arch's check()).

metadata({
	name = "responses",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "A utility library for mocking out the requests Python library",
	website = "https://github.com/getsentry/responses",
	git = "https://github.com/getsentry/responses",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Cramer and Sentry",
		website = "https://github.com/getsentry/responses",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-responses", pacman = "python-responses", apt = "python3-responses" },
	},
	tags = { "python", "library", "testing", "http" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/r/responses/responses-" .. version .. ".tar.gz",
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
			"zoi:@core/python/pyyaml",
			"zoi:@core/python/requests",
			"zoi:@core/python/urllib3",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pyyaml",
			"zoi:@core/python/requests",
			"zoi:@core/python/urllib3",
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-asyncio",
			"zoi:@core/python/pytest-httpserver",
			"zoi:@core/python/tomli-w",
		},
	},
})

local src = "responses-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
import requests, responses
@responses.activate
def run():
    responses.add(responses.GET, 'http://zoi.invalid/x', json={'ok': True}, status=201)
    r = requests.get('http://zoi.invalid/x')
    assert r.status_code == 201 and r.json() == {'ok': True}
    assert len(responses.calls) == 1
run()]==]

function test()
	-- Upstream's tests (Arch Linux's check()), against the staged package;
	-- then a request to a mocked URL gets the registered answer, without
	-- network access.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider responses
		cd - >/dev/null
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
