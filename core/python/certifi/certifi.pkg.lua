local version = ZOI.VERSION or "2026.11.20"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "2bd6c6d7594d0f854a8385f90fa8c233f1fdf0de1f35147b1abe2687215ade19c693dd298e1f11f2803777417f7d53bb1db02c2f0ca7a4131f341645f8ca7b28"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "certifi",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Python package for providing Mozilla's CA Bundle",
	website = "https://github.com/certifi/python-certifi",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The certifi developers",
		website = "https://github.com/certifi/python-certifi",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "certificates", "tls" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/certifi/certifi-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/ca-certificates",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/ca-certificates",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TOP = "certifi-" .. version } }
local src = "certifi-" .. version

function prepare()
	cmd(
		[[
		# As Arch Linux: use the system CA bundle instead of the bundled copy.
		ln -sf /etc/ssl/certs/ca-certificates.crt "$TOP/certifi/cacert.pem"
		sed -i 's/encoding="ascii"/encoding="utf-8"/' "$TOP/certifi/core.py"
	]],
		opts
	)
end

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	-- As Arch Linux: the system CA bundle instead of the bundled copy.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		ln -sf /etc/ssl/certs/ca-certificates.crt "$site/certifi/cacert.pem"
	]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and certifi pointing at the system CA bundle (as
	-- Arch Linux), not a bundled copy.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('certifi') == sys.argv[1], version('certifi')
import os
import certifi
assert os.path.islink(certifi.where()), certifi.where()
assert os.readlink(certifi.where()) == "/etc/ssl/certs/ca-certificates.crt"
PY
	]=],
		{ VER = version }
	)
	return true
end
