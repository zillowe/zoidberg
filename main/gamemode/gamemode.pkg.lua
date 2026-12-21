local version = ZOI.VERSION or "1.8.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds the git tag; upstream signs nothing.
local sha512 =
	"f0b7975d0ded5ccf4f37967cb5f310a60d50eca6bebcdec4909df35197a2b4174cd46ddc689dc9887414115ecac54a95edc2364938cbb484eabef847d662bd3b"

-- Feral's GameMode, a daemon games ask (over D-Bus, through libgamemode or
-- the xdg-desktop-portal GameMode portal) to apply temporary optimisations
-- (CPU governor, I/O and scheduler priorities, GPU performance levels), as
-- Arch Linux builds it: gamemoded as a systemd user service with its
-- polkit-guarded helpers in /usr/lib/gamemode, the client libraries,
-- gamemoderun and gamemodelist, the system's inih (@core/libinih) and
-- sd-bus from systemd, no examples, with upstream's tests (AppStream
-- metadata validation).
--   main: gamemoded, gamemoderun, gamemodelist, libgamemode.so.0,
--         libgamemodeauto.so.0, the services, polkit policy and manual pages
--   dev:  gamemode_client.h, the .so links and the pkg-config files

metadata({
	name = "gamemode",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Daemon and library that let games request temporary system optimisations",
	website = "https://github.com/FeralInteractive/gamemode",
	git = "https://github.com/FeralInteractive/gamemode",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Feral Interactive",
		website = "https://www.feralinteractive.com/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gamemoded", "gamemodelist", "gamemoderun" },
		dev = {},
	},
	sub_provides = {
		main = { "libgamemode.so", "libgamemodeauto.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "gamemoded" },
			hints = { dnf = "gamemode", pacman = "gamemode", apt = "gamemode" },
		},
	},
	tags = { "c", "daemon", "library", "games", "performance", "dbus" },
	sources = {
		{
			url = "https://github.com/FeralInteractive/gamemode/archive/" .. version .. "/gamemode-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/libinih",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					-- upstream's tests (appstreamcli validate)
					"zoi:@main/appstream",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/dbus",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/libinih",
					"zoi:@core/polkit",
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@main/gamemode",
				},
			},
		},
	},
})

local src = "gamemode-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgamemode.so",
	"usr/lib/libgamemodeauto.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "--libexecdir=/usr/lib/gamemode", "-Dwith-examples=false" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the staged daemon,
		-- libraries and service files. gamemoded -t needs a session bus.
		main = [[
			meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/gamemoded" -v | grep -qF "$VER"
			test -e "$ROOT/usr/lib/libgamemode.so.0"
			test -e "$ROOT/usr/lib/libgamemodeauto.so.0"
			readelf -d "$ROOT/usr/bin/gamemoded" | grep -q 'libinih'
			readelf -d "$ROOT/usr/bin/gamemoded" | grep -q 'libsystemd'
			test -x "$ROOT/usr/bin/gamemoderun"
			ls "$ROOT"/usr/lib/systemd/user/gamemoded.service >/dev/null
			ls "$ROOT"/usr/share/polkit-1/actions/com.feralinteractive.GameMode.policy >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/gamemode_client.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gamemode)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
