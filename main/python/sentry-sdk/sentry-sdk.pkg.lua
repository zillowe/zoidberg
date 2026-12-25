local version = ZOI.VERSION or "3.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the 3.1.0 tag, as Arch Linux downloads it; the hash
-- matches Arch Linux's PKGBUILD (sha256: Fedora is still at 2.48.0).
-- Upstream signs nothing.
local sha256 = "6d5d07031da921d2276f4d1d0cb24e6adacd0df0328b5f30b508372263621024"

-- The Sentry SDK for Python, as Arch Linux's python-sentry_sdk: the core
-- client with its standard library integrations (urllib3 and certifi for
-- the transport). The web framework integrations work once their framework
-- is installed (none is packaged for that). DrKonqi's crash report upload
-- (drkonqi-sentry-postman's Python side) uses it. Upstream's tests need
-- dozens of framework packages, so test() sends an event through the SDK
-- to an in-process transport instead.

metadata({
	name = "sentry-sdk",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "The official Python SDK for Sentry.io",
	website = "https://sentry.io/for/python/",
	git = "https://github.com/getsentry/sentry-python",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sentry Team and Contributors",
		website = "https://github.com/getsentry/sentry-python",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "crash-reporting", "monitoring" },
	sources = {
		{
			url = "https://github.com/getsentry/sentry-python/archive/refs/tags/" .. version .. ".tar.gz",
			name = "python-sentry_sdk-" .. version .. ".tar.gz",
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
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/certifi",
			"zoi:@core/python/urllib3",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/certifi",
			"zoi:@core/python/urllib3",
		},
	},
})

local src = "sentry-python-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and an event captured through a transport that
	-- keeps it in memory.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('sentry-sdk') == sys.argv[1], version('sentry-sdk')
import sentry_sdk
from sentry_sdk.transport import Transport
sent = []
class Keep(Transport):
    def capture_envelope(self, envelope):
        sent.append(envelope)
sentry_sdk.init(dsn='https://key@example.invalid/1', transport=Keep, default_integrations=False)
sentry_sdk.capture_message('hello from the package test')
sentry_sdk.flush()
assert sent, 'no event sent'
PY
	]=],
		{ VER = version }
	)
	return true
end
