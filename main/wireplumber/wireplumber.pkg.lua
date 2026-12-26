local version = ZOI.VERSION or "0.5.21"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the 0.5.21 tag; the hash matches Gentoo's Manifest.
-- Arch Linux builds the same tag from git. Upstream signs nothing.
local sha512 =
	"323c4dbd47fdd511278ce2d766cba902fe1de615a1e150a1affb1ebf74870751db3192f230aa753f06d5f2fe7c271f48a7fe75506de965b9e49177591de244c6"
local series = version:match("^(%d+%.%d+)")

-- As Arch Linux builds it: the system Lua (@core/lua), systemd (logind,
-- not elogind), the user service and the system service, the GObject
-- introspection data, and upstream's tests (which run PipeWire's audio
-- plugins and a private D-Bus). Split as Arch Linux:
--   main:            the wireplumber daemon, wpctl, wpexec, the Lua scripts
--                    and configuration, the user unit [wireplumber]
--   libs:            libwireplumber and its typelib [libwireplumber]
--   dev:             the headers, .so link, pkg-config file and GIR
--   system-services: the system-wide units [wireplumber-system-services]
--   docs:            the HTML documentation (Doxygen, Breathe, Sphinx with
--                    the Read the Docs theme, Graphviz) [wireplumber-docs]
-- As Arch Linux's install script (systemctl --global enable): the service
-- is enabled for every user in the vendor unit directory, as the
-- pipewire-session-manager alias pipewire.service asks for and in
-- pipewire.service.wants.

metadata({
	name = "wireplumber",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Session and policy manager for PipeWire",
	website = "https://pipewire.pages.freedesktop.org/wireplumber/",
	git = "https://gitlab.freedesktop.org/pipewire/wireplumber",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "George Kiagiadakis, Collabora and the WirePlumber contributors",
		website = "https://gitlab.freedesktop.org/pipewire/wireplumber",
	},
	sub_packages = { "main", "libs", "dev", "system-services", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "wireplumber", "wpctl", "wpexec" },
		libs = {},
		dev = {},
		["system-services"] = {},
		docs = {},
	},
	sub_provides = {
		main = { "pipewire-session-manager" },
		libs = { "libwireplumber-" .. series .. ".so" },
		dev = {},
		["system-services"] = {},
		docs = {},
	},
	conflicts = { "pipewire-media-session" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "wireplumber", "wpctl" },
			hints = { dnf = "wireplumber", pacman = "wireplumber", apt = "wireplumber" },
		},
		libs = {
			libs = { "libwireplumber-" .. series .. ".so.0" },
			hints = { dnf = "wireplumber-libs", pacman = "libwireplumber", apt = "libwireplumber-0.5-0" },
		},
	},
	tags = {
		"c",
		"lua",
		"audio",
		"video",
		"daemon",
		"pipewire",
	},
	sources = {
		{
			-- GitLab there may send the archive with another compression, which
			-- fails the hash; Gentoo keeps the original.
			url = {
				"https://gitlab.freedesktop.org/pipewire/wireplumber/-/archive/"
					.. version
					.. "/wireplumber-"
					.. version
					.. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/75/wireplumber-" .. version .. ".tar.bz2",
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
					-- dbus-daemon, for upstream's D-Bus tests
					"zoi:@core/dbus",
					-- the documentation
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/lua",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python/lxml",
					"zoi:@core/python/sphinx",
					"zoi:@core/python/sphinx-rtd-theme",
					"zoi:@core/systemd",
					"zoi:@main/graphviz",
					"zoi:@main/pipewire",
					-- the audio plugins, for upstream's tests (Arch's
					-- checkdepends)
					"zoi:@main/pipewire:audio",
					"zoi:@main/pipewire:dev",
					"zoi:@main/python/breathe",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/lua",
					"zoi:@core/systemd:libs",
					"zoi:@main/pipewire",
					"zoi:@main/pipewire:libs",
					"zoi:@main/wireplumber:libs",
				},
			},
			libs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/pipewire:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/pipewire:dev",
					"zoi:@main/wireplumber:libs",
				},
			},
			["system-services"] = {
				required = {
					"zoi:@main/pipewire:system-services",
					"zoi:@main/wireplumber",
				},
			},
			docs = {},
		},
	},
})

local src = "wireplumber-" .. version
local libs_files = { "usr/lib/libwireplumber-" .. series .. ".so.*", "usr/lib/girepository-1.0" }
local dev_files = {
	"usr/include",
	"usr/lib/libwireplumber-" .. series .. ".so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local system_files = { "usr/lib/systemd/system" }
local docs_files = { "usr/share/doc/wireplumber/html" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddoc=enabled",
			"-Delogind=disabled",
			"-Dintrospection=enabled",
			"-Dsystem-lua=true",
			"-Dsystemd=enabled",
			"-Dsystemd-system-service=true",
			"-Dsystemd-user-service=true",
			"-Dtests=true",
			"-Ddbus-tests=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(libs_files)
		files.remove(dev_files)
		files.remove(system_files)
		files.remove(docs_files)
		sh.run([[
			user="$ROOT/usr/lib/systemd/user"
			ln -s wireplumber.service "$user/pipewire-session-manager.service"
			install -dm755 "$user/pipewire.service.wants"
			ln -s ../wireplumber.service "$user/pipewire.service.wants/wireplumber.service"
			install -Dm644 "$SRC"/NEWS* "$SRC"/README* -t "$ROOT/usr/share/doc/wireplumber"
		]], { SRC = src })
	elseif sub == "libs" then
		files.keep(libs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "system-services" then
		files.keep(system_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- daemon, scripts and unit links.
		main = [[
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/wireplumber"
			test -d "$ROOT/usr/share/wireplumber/scripts"
			test -f "$ROOT/usr/share/wireplumber/wireplumber.conf"
			test -L "$ROOT/usr/lib/systemd/user/pipewire-session-manager.service"
			test -L "$ROOT/usr/lib/systemd/user/pipewire.service.wants/wireplumber.service"
			readelf -d "$ROOT/usr/lib/wireplumber-$SERIES/libwireplumber-module-lua-scripting.so" | grep -q 'liblua'
		]],
		libs = [[
			test -e "$ROOT/usr/lib/libwireplumber-$SERIES.so.0"
			test -f "$ROOT/usr/lib/girepository-1.0/Wp-$SERIES.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/wireplumber-$SERIES/wp/wp.h"
			test -f "$ROOT/usr/share/gir-1.0/Wp-$SERIES.gir"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion wireplumber-$SERIES)" = "$VER"
		]],
		["system-services"] = [[
			ls "$ROOT"/usr/lib/systemd/system/wireplumber*.service >/dev/null
		]],
		docs = [[
			test -f "$ROOT/usr/share/doc/wireplumber/html/index.html"
			grep -rqs 'wp_core_new' "$ROOT/usr/share/doc/wireplumber/html"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version, SERIES = series })
	end
	return true
end
