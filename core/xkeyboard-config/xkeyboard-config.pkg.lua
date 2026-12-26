local version = ZOI.VERSION or "2.49"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream published no tarball of its own for 2.49 (X.Org's directory stops
-- at 2.48), so this is GitLab's archive of the release tag; Arch Linux builds
-- the same tag from git. Its .tar.gz, unpacked, is the same tarball and
-- matches Alpine Linux's sha512sums.
local sha512 =
	"e7d84c228dc6e6850cd9c3eeb58daa7a409911954380c6d491661770b90904a5f5935e99dabbfbbfdf272d21a81390f3302dd0584d5a1ee0e47db98c6205ad04"

-- As Arch Linux builds it: the XKB keyboard database (keycodes, symbols,
-- layouts and rules) in /usr/share/xkeyboard-config-2, with the legacy
-- /usr/share/X11/xkb link, the compatibility rules and the "xorg" rules
-- links, its manual page and translations, and an empty /var/lib/xkb for the
-- X server's compiled keymaps. Upstream's tests run as Arch Linux runs them:
-- the group-name check and the pytest suite (keymaps compiled with
-- libxkbcommon's Python bindings, spread over CPUs with pytest-xdist).

-- First build: while true, the tests go without @core/libxkbcommon and
-- @core/python/xkbcommon (both depend on this package, a cycle among
-- packages never published before): only the group-name check runs, not
-- the pytest suite (meson test 'verify group names'). The dependencies only
-- the full build has are wrapped in full_build_only(...), last in their
-- lists. Set false after the first publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "xkeyboard-config",
	repo = "core",
	version = version,
	revision = "3",
	description = "X keyboard configuration files",
	website = "https://www.freedesktop.org/wiki/Software/XKeyboardConfig/",
	git = "https://gitlab.freedesktop.org/xkeyboard-config/xkeyboard-config",
	-- As Alpine Linux (Arch Linux has LicenseRef-xkeyboard-config for the
	-- same MIT-style notices in COPYING).
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sergey Udaltsov and the xkeyboard-config contributors",
		website = "https://www.freedesktop.org/wiki/Software/XKeyboardConfig/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "x11", "wayland", "keyboard", "xkb", "data" },
	sources = {
		{
			-- GitLab sometimes sends a tag's archive in another format than
			-- the one asked for; Gentoo keeps the same file.
			url = {
				"https://gitlab.freedesktop.org/xkeyboard-config/xkeyboard-config/-/archive/xkeyboard-config-"
					.. version
					.. "/xkeyboard-config-xkeyboard-config-"
					.. version
					.. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/0b/xkeyboard-config-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					-- msgfmt, for the translated descriptions
					"zoi:@core/gettext",
					-- xsltproc, for the manual page
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
				},
			},
		},
	},
	-- The pytest suite, which meson enables when it finds pytest (spread
	-- with xdist) at setup. Test dependencies only: libxkbcommon and its
	-- bindings depend on this package, so they cannot be build
	-- dependencies; test() configures the suite once they are installed.
	test = {
		required = {
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-xdist",
			full_build_only("zoi:@core/libxkbcommon", "zoi:@core/python/xkbcommon"),
		},
	},
})

local src = "xkeyboard-config-xkeyboard-config-" .. version

function build()
	meson.setup(src, "build", { "-Dcompat-rules=true", "-Dxorg-rules-symlinks=true" })
	meson.compile("build")
end

function package()
	meson.install("build")
	sh.run([[install -dm755 "$ROOT/var/lib/xkb"]])
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[[
		# Reconfigured now that pytest is installed, so meson sets up the
		# pytest suite; it runs with the group-name check.
		meson setup --reconfigure build "$SRC"
		meson test -C build --list | grep -q pytest
		if [ "$FIRST_BUILD" = 0 ]; then
			meson test -C build --print-errorlogs
		else
			# The pytest suite compiles keymaps with libxkbcommon (not
			# there on the first build).
			meson test -C build --print-errorlogs 'verify group names'
		fi
		d="$ROOT/usr/share/xkeyboard-config-2"
		test -f "$d/rules/evdev"
		test -f "$d/rules/evdev.xml"
		test -f "$d/symbols/us"
		# (An absolute link, so not followed in the staged root.)
		test "$(readlink "$ROOT/usr/share/X11/xkb")" = /usr/share/xkeyboard-config-2
		test -e "$d/rules/xorg"
		ls "$ROOT"/usr/share/man/man7/xkeyboard-config.7* >/dev/null
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion xkeyboard-config)" = "$VER"
	]],
		{ SRC = src, VER = version, FIRST_BUILD = first_build and "1" or "0" }
	)
	return true
end
