local version = ZOI.VERSION or "1.13.1"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 = "772858da8538ddde12350f086a01085c274b564134ae52e3c5a106fcc4aa1f17527266f92153580b20c81621313ab3c4da0c9aa97c5a32aeb10a94e0558cc711"
-- (Fedora builds GitHub's archive of the tag, a different file with the same
-- code.)
-- Meson's release managers, from upstream's docs/markdown/Releasing.md, both
-- listed as valid keys by Arch Linux: Jussi Pakkanen, who makes most
-- releases, and Eli Schwartz, who signs with the subkey
-- 60411304C09D36628340EEFFCEB167EFB5722BD6.
local signing_keys = {
	"19E2D6D9B46D8DAA6288F877C24E631BABB1FE70",
	"BD27B07A5EF45C2ADAF70E0484818A6819AF4A9B",
}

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
	sources = {
		{
			url = "https://github.com/mesonbuild/meson/releases/download/" .. version .. "/meson-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- test() builds a project with the staged meson.
					"zoi:@core/gcc",
					"zoi:@core/ninja",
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
local opts = { check = true, env = { VER = version } }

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
	-- Arch Linux runs meson's whole project suite, which takes hours. Here
	-- the staged meson configures, builds, tests and installs a small C
	-- project of its own: a shared library and a program linked to it,
	-- a configuration header, a unit test and a generated pkg-config file.
	cmd(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site"
		test "$("$ROOT/usr/bin/meson" --version)" = "$VER"
		w="$(mktemp -d "$PWD/meson-test.XXXXXX")"
		mkdir "$w/src"
		cat > "$w/src/meson.build" <<'EOF'
project('zoitest', 'c', version : '1.2.3')
conf = configuration_data()
conf.set('ANSWER', 42)
configure_file(output : 'config.h', configuration : conf)
lib = shared_library('zoi', 'zoi.c', version : '1.2.3', install : true)
exe = executable('zoiprog', 'main.c', link_with : lib, install : true)
test('answer', exe, args : ['42'])
import('pkgconfig').generate(lib, description : 'meson test')
EOF
		printf '#include "config.h"\nint zoi_answer(void) { return ANSWER; }\n' > "$w/src/zoi.c"
		printf '#include <stdlib.h>\nint zoi_answer(void);\nint main(int c, char **v) { return c > 1 && zoi_answer() == atoi(v[1]) ? 0 : 1; }\n' > "$w/src/main.c"
		M="$ROOT/usr/bin/meson"
		"$M" setup --prefix=/usr --libdir=lib "$w/build" "$w/src"
		"$M" compile -C "$w/build"
		"$M" test -C "$w/build" --print-errorlogs
		DESTDIR="$w/dest" "$M" install -C "$w/build" --quiet
		test -x "$w/dest/usr/bin/zoiprog"
		test -L "$w/dest/usr/lib/libzoi.so"
		grep -qx 'Version: 1.2.3' "$w/dest/usr/lib/pkgconfig/zoi.pc"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
