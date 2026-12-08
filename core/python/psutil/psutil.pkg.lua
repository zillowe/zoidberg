local version = ZOI.VERSION or "7.2.2"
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://files.pythonhosted.org/packages/source/p/psutil"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "psutil-$VER.tar.gz"
		echo "$SHA512  psutil-$VER.tar.gz" | sha512sum -c -
		tar -xf "psutil-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "psutil-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "psutil-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
	]],
		opts
	)
	zlicense("psutil-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python -c "import psutil; print(psutil.__version__, psutil.cpu_count())"
	]],
		opts
	)
	return true
end
