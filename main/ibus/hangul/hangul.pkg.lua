local version = ZOI.VERSION or "1.5.5"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with its generated
-- configure script); the hash matches Fedora's sources file (sha512).
-- Upstream signs nothing (Arch Linux builds GitHub's archive of the tag).
local sha512 =
	"c95900b8f47fc69dda04b6a41a1965a6d3a293727749b72bd234d6e899558dffce669df29a4e8c9dcc53d9f7b6cb18e84c4b0c55ef143731a894e0b5693c0722"

-- IBus's Korean engine, on libhangul (@main/libhangul), as Arch Linux
-- builds it: the engine, its Python GTK 3 setup tool and the Hanja
-- and symbol data, with Fedora's two patches: key events from GNOME's
-- on-screen keyboard (patches/0001), and the engine starting the setup
-- tool by its path in /usr/lib/ibus, which is not on PATH (patches/0002).
-- Upstream's tests run in test() without the GUI test, as Fedora's
-- %check runs them. Fedora Workstation installs it by default (its
-- input-methods group).

metadata({
	name = "hangul",
	repo = "main/ibus",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Korean input method engine for IBus",
	website = "https://github.com/libhangul/ibus-hangul",
	git = "https://github.com/libhangul/ibus-hangul",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Choe Hwanjin, Peng Huang and the ibus-hangul contributors",
		website = "https://github.com/libhangul/ibus-hangul",
	},
	replaces = { "@main/ibus-hangul<=1.5.5" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "ibus-hangul", pacman = "ibus-hangul", apt = "ibus-hangul" },
	},
	tags = { "c", "input-method", "i18n", "korean" },
	sources = {
		{
			url = "https://github.com/libhangul/ibus-hangul/releases/download/"
				.. version
				.. "/ibus-hangul-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
		{ path = "patches/0001-support-on-screen-keyboard-key-events.patch" },
		{ path = "patches/0002-run-setup-by-absolute-path.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/ibus:dev",
					"zoi:@main/libhangul:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/python",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/ibus",
			"zoi:@main/ibus:libibus",
			"zoi:@main/iso-codes",
			"zoi:@main/libhangul",
			"zoi:@main/python/pygobject",
		},
	},
})

local src = "ibus-hangul-" .. version
local patches = {
	"0001-support-on-screen-keyboard-key-events.patch",
	"0002-run-setup-by-absolute-path.patch",
}

function prepare()
	once.run("prepared", function()
		-- The release's own copy needs Python's module imp, gone since 3.12.
		sh.run([[cp "$(ls -d /usr/share/automake-* | tail -n1)"/py-compile "$SRC/py-compile"]], { SRC = src })
		for _, p in ipairs(patches) do
			sh.run([[cd "$SRC" && patch -Np1 -i "../$P"]], { SRC = src, P = p })
		end
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--libexecdir=/usr/lib/ibus",
			"--disable-static",
			"--with-python=python3",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests without the GUI one (as Fedora's %check), then the
	-- staged engine, its component, the setup tool and the data.
	sh.run([[
		make -C "$SRC" check DISABLE_GUI_TESTS=ibus-hangul VERBOSE=1
		readelf -d "$ROOT/usr/lib/ibus/ibus-engine-hangul" | grep -q 'libhangul\.so'
		strings "$ROOT/usr/lib/ibus/ibus-engine-hangul" | grep -qx /usr/lib/ibus
		test -x "$ROOT/usr/lib/ibus/ibus-setup-hangul"
		grep -q '/usr/lib/ibus/ibus-engine-hangul' "$ROOT/usr/share/ibus/component/hangul.xml"
		test -f "$ROOT/usr/share/glib-2.0/schemas/org.freedesktop.ibus.engine.hangul.gschema.xml"
		test -s "$ROOT/usr/share/ibus-hangul/setup/main.py"
	]], { SRC = src })
	return true
end
