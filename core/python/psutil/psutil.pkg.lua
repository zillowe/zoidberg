local version = ZOI.VERSION or "7.2.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "2de05c69d152a8582a4d8f1f02233cae5927baaa35f8797e4b0745f33e6b3c7239b9a54b719b0582b0b6c5b4bbc86d2e1e226c3e9854e4e5be9c5e349c704961"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest.
-- (Arch Linux builds GitHub's archive of the release tag; the sdist is the
-- same release, without the CI and development files.)

metadata({
	name = "psutil",
	repo = "core/python",
	version = version,
	revision = "2",
	-- Moved from @core/python-psutil.
	replaces = { "@core/python-psutil<=7.2.2" },
	debug = { sub_package = true },
	description = "A cross-platform process and system utilities module for Python",
	website = "https://github.com/giampaolo/psutil",
	git = "https://github.com/giampaolo/psutil",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Giampaolo Rodola",
		website = "https://github.com/giampaolo/psutil",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "process", "system-info" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/psutil/psutil-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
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
})

local src = "psutil-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and its compiled module reading this process and
	-- the machine from /proc.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('psutil') == sys.argv[1], version('psutil')
import os
import psutil
p = psutil.Process(os.getpid())
assert p.pid == os.getpid() and p.name()
assert psutil.cpu_count() >= 1
assert psutil.virtual_memory().total > 0
assert os.getpid() in psutil.pids()
PY
	]=],
		{ VER = version }
	)
	return true
end
