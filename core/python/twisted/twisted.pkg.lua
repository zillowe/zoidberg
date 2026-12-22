local version = ZOI.VERSION or "26.10.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"e481c2172ab7ae32fb31c6e3882a0658ee28c6282a2094644b2240f5489f841ab470ea9163b795d6830a00794331ea669176fa1a61b9e8dd8a3a60252b408d25"
-- GitHub's archive of the twisted-26.10.0 tag; the hash matches Alpine
-- Linux's APKBUILD (sha512). Arch Linux builds the same tag from git.

-- As Arch Linux's python-twisted: a wheel built with hatchling and
-- installed with installer, with Arch's runtime dependencies. Its optional
-- extras (conch's bcrypt/cryptography/pyasn1, TLS's pyOpenSSL and
-- service-identity, HTTP/2, websockets) stay optional as in Arch Linux.
--
-- Arch Linux's check() runs the whole trial suite under Xvfb and ignores
-- its result; it needs GTK, Tk and a dozen Python modules not all packaged.
-- test() runs the core suites (Deferreds, failures, task scheduling and the
-- HTTP server) with the staged package's trial.

metadata({
	name = "twisted",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "An asynchronous networking framework written in Python",
	website = "https://twisted.org/",
	git = "https://github.com/twisted/twisted",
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
	bins = { "cftp", "ckeygen", "conch", "mailmail", "pyhtmlizer", "tkconch", "trial", "twist", "twistd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-twisted", pacman = "python-twisted", apt = "python3-twisted" },
	},
	tags = { "python", "library", "networking", "async" },
	sources = {
		{
			url = "https://github.com/twisted/twisted/archive/twisted-" .. version .. ".tar.gz",
			name = "twisted-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatchling",
					"zoi:@core/python/incremental",
					"zoi:@core/python/installer",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/attrs",
			"zoi:@core/python/automat",
			"zoi:@core/python/constantly",
			"zoi:@core/python/hyperlink",
			"zoi:@core/python/incremental",
			"zoi:@core/python/typing-extensions",
			"zoi:@core/python/zope-interface",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/attrs",
			"zoi:@core/python/automat",
			"zoi:@core/python/constantly",
			"zoi:@core/python/hyperlink",
			"zoi:@core/python/typing-extensions",
			"zoi:@core/python/zope-interface",
		},
	},
})

local src = "twisted-twisted-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Twisted's core suites with the staged trial (from a scratch directory,
	-- where trial keeps its _trial_temp), those that need neither PyHamcrest
	-- nor cython-test-exception-raiser, which are not packaged (and not
	-- test_static, which fails as root); then twistd reports the packaged
	-- version.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		w="$(mktemp -d)"
		cd "$w"
		PYTHONDONTWRITEBYTECODE=1 python3 -m twisted.trial \
			twisted.test.test_iutils twisted.test.test_loopback \
			twisted.test.test_protocols twisted.test.test_task \
			twisted.web.test.test_resource \
			twisted.web.test.test_webclient twisted.logger.test
		cd - >/dev/null
		rm -rf "$w"
		"$ROOT/usr/bin/twistd" --version | grep -F "$VER"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
