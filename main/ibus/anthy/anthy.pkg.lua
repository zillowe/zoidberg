local version = ZOI.VERSION or "1.5.18"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with its generated
-- configure script); the hash matches the checksum file upstream publishes
-- beside it (ibus-anthy-1.5.18.tar.gz.sum) and Fedora 45's sources file
-- (sha512). Upstream signs nothing (Arch Linux builds the git tag).
local sha512 =
	"4496f0e73bd3e86906679d92f93882424e130737be81b69c55595f4de089842cc53653b47e09a91464a75ac601a9ea8a67225b0055530d2955e4fa0faa30b2e6"

-- IBus's Japanese engine, on Anthy Unicode (@main/anthy-unicode, which its
-- configure prefers over the original Anthy, as Fedora builds it), with
-- Fedora's GNOME settings: the engine follows the session's keyboard
-- layout (--with-layout=default) instead of forcing the Japanese one,
-- Ctrl+Space also toggles it, its bridge-mode hotkeys are set, and it
-- starts in Hiragana mode (Fedora's patch, patches/0001). Otherwise as
-- Arch Linux builds it: the Python engine and GTK 3 setup tool, the
-- libanthygobject wrapper with its introspection data, the zip code
-- dictionary from Anthy Unicode's data. The dictionary tool Kasumi is
-- not packaged; the setup tool's button for it stays unusable. Fedora's
-- 1.5.19 alpha releases are not used. test() runs upstream's data check
-- (as Fedora's %check). Fedora Workstation installs it by default (its
-- input-methods group).
-- Split into main (the engine, setup tool, library, typelib and data) and
-- dev (headers, .so link and GIR; Fedora's ibus-anthy-devel).

metadata({
	name = "anthy",
	repo = "main/ibus",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Japanese input method Anthy IMEngine for IBus Framework",
	website = "https://github.com/ibus/ibus/wiki",
	git = "https://github.com/ibus/ibus-anthy",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Takao Fujiwara, Peng Huang and the ibus-anthy contributors",
		website = "https://github.com/ibus/ibus-anthy",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libanthygobject-1.0.so" },
		dev = {},
	},
	replaces = { "@main/ibus-anthy<=1.5.18" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "ibus-anthy", pacman = "ibus-anthy", apt = "ibus-anthy" },
		},
	},
	tags = { "python", "input-method", "i18n", "japanese" },
	sources = {
		{
			url = "https://github.com/ibus/ibus-anthy/releases/download/"
				.. version
				.. "/ibus-anthy-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/0001-default-hiragana-input-mode.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/anthy-unicode",
					"zoi:@main/anthy-unicode:dev",
					"zoi:@main/ibus:dev",
					"zoi:@main/ibus:libibus",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/python",
					"zoi:@main/anthy-unicode",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/ibus",
					"zoi:@main/ibus:libibus",
					"zoi:@main/python/pycairo",
					"zoi:@main/python/pygobject",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/anthy-unicode:dev",
					"zoi:@main/ibus/anthy",
				},
			},
		},
	},
})

local src = "ibus-anthy-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libanthygobject-1.0.so",
	"usr/share/gir-1.0",
}

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && patch -Np1 -i ../0001-default-hiragana-input-mode.patch]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--libexecdir=/usr/lib/ibus",
			"--disable-static",
			"--with-python=python3",
			"--with-layout=default",
			"--with-hotkeys",
			"--with-on-off-keys='Zenkaku_Hankaku', 'Ctrl+space', 'Ctrl+J'",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's check of the era table (as Fedora's %check), then the
		-- staged engine, its description with Fedora's settings, the
		-- library and typelib.
		main = [[
			LANG=C.UTF-8 make -C "$SRC/data" check
			test -x "$ROOT/usr/lib/ibus/ibus-engine-anthy"
			test -x "$ROOT/usr/lib/ibus/ibus-setup-anthy"
			comp="$ROOT/usr/share/ibus/component/anthy.xml"
			grep -q '/usr/lib/ibus/ibus-engine-anthy' "$comp"
			engines="$ROOT/usr/share/ibus-anthy/engine/default.xml"
			grep -q '<layout>default</layout>' "$engines"
			grep -q '<hotkeys>Control+space,Zenkaku_Hankaku</hotkeys>' "$engines"
			set -- "$ROOT"/usr/lib/libanthygobject-1.0.so.*
			readelf -d "$1" | grep -q 'libanthy-unicode\.so'
			test -s "$ROOT/usr/lib/girepository-1.0/Anthy-9000.typelib"
			schema="$ROOT/usr/share/glib-2.0/schemas/org.freedesktop.ibus.engine.anthy.gschema.xml"
			grep -A1 '<key name="input-mode"' "$schema" | grep -q '<default>0</default>'
			grep -q "Ctrl+space" "$schema"
			test -s "$ROOT/usr/share/ibus-anthy/engine/engine.py"
		]],
		dev = [[
			test -d "$ROOT/usr/include/ibus-anthy-1.0"
			test -s "$ROOT/usr/share/gir-1.0/Anthy-9000.gir"
			test -L "$ROOT/usr/lib/libanthygobject-1.0.so"
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
