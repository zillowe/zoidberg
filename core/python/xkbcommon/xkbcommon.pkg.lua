local version = ZOI.VERSION or "1.5.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"783706e822fce99c20f8c994a09a1e340aca65482c9ad63d0d0badbb74585811d23fd7ae6429e439b904afb7b45c78a90f6cc2a982992df684ba587b43f7b40d"
-- GitHub's archive of the v1.5.1 tag; the hash matches Arch Linux's
-- PKGBUILD (sha512). Upstream signs nothing.

-- As Arch Linux's python-xkbcommon (libxkbcommon's CFFI bindings;
-- xkeyboard-config's tests use them): the extension built with setuptools
-- against libxkbcommon and installed with installer, and upstream's tests
-- with the X11 locales (libX11) and the keyboard data.

metadata({
	name = "xkbcommon",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Bindings for libxkbcommon using cffi",
	website = "https://github.com/sde1000/python-xkbcommon",
	git = "https://github.com/sde1000/python-xkbcommon",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stephen Early",
		website = "https://github.com/sde1000",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-xkbcommon", pacman = "python-xkbcommon", apt = "python3-xkbcommon" },
	},
	tags = { "python", "library", "keyboard", "bindings" },
	sources = {
		{
			url = "https://github.com/sde1000/python-xkbcommon/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "python-xkbcommon-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/libxkbcommon",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cffi",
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
			"zoi:@core/libxkbcommon",
			"zoi:@core/python",
			"zoi:@core/python/cffi",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
			"zoi:@core/xkeyboard-config",
			"zoi:@core/xorg/libx11",
		},
	},
})

local src = "python-xkbcommon-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
from xkbcommon import xkb
ctx = xkb.Context()
km = ctx.keymap_new_from_names(layout='us')
state = km.state_new()
assert state.key_get_string(38) == 'a'
assert version('xkbcommon') == VER, version('xkbcommon')]==]

function test()
	-- Upstream's tests against the staged extension (the tree's sources kept
	-- off the path), with the X11 locales as Arch Linux runs them; then a US
	-- keymap maps keycode 38 to a.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		export XLOCALEDIR=/usr/share/X11/locale
		cd "$SRC"
		PYTHONDONTWRITEBYTECODE=1 python3 -P -m pytest -p no:cacheprovider --import-mode=importlib
		python3 -P -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
