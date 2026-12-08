local version = ZOI.VERSION or "1.12.1"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 = "64c75f9e4165e35059d560c8bb1e13f61893e391396974bf7b8b229491cd712f81e69d8ccabc55e2b49b1268d957ac8d365c258fce3e2c65c7634d140612da02"
-- Release signing key (Jussi Pakkanen), meson's lead developer; listed as a
-- valid key by Arch Linux.
local signing_key = "19E2D6D9B46D8DAA6288F877C24E631BABB1FE70"

metadata({
	name = "meson",
	repo = "core",
	version = version,
	revision = "1",
	description = "High productivity build system",
	website = "https://mesonbuild.com/",
	git = "https://github.com/mesonbuild/meson",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Meson development team",
		website = "https://mesonbuild.com/",
	},
	bins = { "meson" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "meson" },
		hints = { dnf = "meson", pacman = "meson" },
	},
	tags = { "python", "build-tool", "meson" },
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/ninja",
			"zoi:@core/python",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "meson-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://github.com/mesonbuild/meson/releases/download/$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/meson-$VER.tar.gz" -o "meson-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/meson-$VER.tar.gz.asc" -o "meson-$VER.tar.gz.asc"
		echo "$SHA512  meson-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "meson-$VER.tar.gz"]], opts)
end

function build()
	-- Arch Linux also builds the reference manual, which needs
	-- python-strictyaml and python-aiohttp; the man page comes with the
	-- release tarball.
	cmd(
		[[
		cd "meson-$VER"
		python -m build --wheel --no-isolation
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "meson-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl

		install -d "$ROOT/usr/share/vim/vimfiles"
		cp -rt "$ROOT/usr/share/vim/vimfiles" data/syntax-highlighting/vim/*/
		install -Dm644 data/shell-completions/bash/* -t "$ROOT/usr/share/bash-completion/completions"
		install -Dm644 data/shell-completions/zsh/* -t "$ROOT/usr/share/zsh/site-functions"
	]],
		opts
	)
	zman("meson-" .. version .. "/man/meson.1")
	zlicense("meson-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		test "$(PYTHONPATH="$site" python -m mesonbuild.mesonmain --version)" = "$VER"
	]],
		opts
	)
	return true
end
