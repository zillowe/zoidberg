local version = ZOI.VERSION or "3.3.2"
local sha512 = "0815c21cf77bd3b9b7fe858ada197a023b0e401b6389bbdf55c193d776ede8d649e2d0f8f3d687518daa57c07d3ac7c68f4f3857150fed081a6c53582642dfa1"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest.

metadata({
	name = "cython",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C-Extensions for Python",
	website = "https://cython.org/",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The cython developers",
		website = "https://cython.org/",
	},
	bins = { "cygdb", "cygdb3", "cython", "cython3", "cythonize", "cythonize3" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cython" },
		hints = { dnf = "python3-cython", pacman = "cython" },
	},
	tags = { "python", "compiler" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/gcc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "cython-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.pythonhosted.org/packages/source/c/cython/cython-$VER.tar.gz" \
			-o "cython-$VER.tar.gz"
		echo "$SHA512  cython-$VER.tar.gz" | sha512sum -c -
		tar -xf "cython-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		python -m build --wheel --no-isolation --skip-dependency-check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		python -m installer --destdir="$ROOT" dist/*.whl
		# As Arch Linux: also as cython3, cythonize3 and cygdb3.
		for f in cygdb cython cythonize; do
			mv "$ROOT/usr/bin/$f" "$ROOT/usr/bin/${f}3"
			ln -s "${f}3" "$ROOT/usr/bin/$f"
		done
	]],
		opts
	)
	zlicense("cython-" .. version .. "/LICENSE.txt")
end

function test()
	cmd(
		[[
		ls "$ROOT"/usr/lib/python3*/site-packages/cython-"$VER".dist-info/METADATA
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "import Cython"
	]],
		opts
	)
	return true
end
