local version = ZOI.VERSION or "0.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (freedesktop.org); the hash matches Alpine
-- Linux's APKBUILD (sha512). The release tarball is not signed (Arch Linux
-- builds the signed git tag, which needs a checkout).
local sha512 =
	"ea1246acdb50dafd9ced9914ec3c8f0d499c0ca3cfd447b43a444c768a6e9ea7135e5c42d9ca0089354698ac235bd86d42f12c70a3a17c9c79f998c07461f7ab"

-- The X11 startup notification protocol (busy cursors and task bar entries
-- while an application starts), for libwnck and X11 window managers and
-- launchers, built as Arch Linux's startup-notification with autotools,
-- linked with --as-needed as Arch. Split into main (the library) and dev
-- (headers, .so link and pkg-config file).

metadata({
	name = "startup-notification",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to monitor and display application startup",
	website = "https://www.freedesktop.org/wiki/Software/startup-notification/",
	git = "https://gitlab.freedesktop.org/xdg/startup-notification",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Havoc Pennington, Julien Danjou and the startup-notification contributors",
		website = "https://gitlab.freedesktop.org/xdg/startup-notification",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libstartup-notification-1.so" },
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
			libs = { "libstartup-notification-1.so.0" },
			hints = { dnf = "startup-notification", pacman = "startup-notification", apt = "libstartup-notification0" },
		},
	},
	tags = { "c", "library", "x11", "desktop" },
	sources = {
		{
			url = "https://www.freedesktop.org/software/startup-notification/releases/startup-notification-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/xcb-util:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/xcb-util",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@main/startup-notification",
				},
			},
		},
	},
})

local src = "startup-notification-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libstartup-notification-1.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--sysconfdir=/etc", "--localstatedir=/var", "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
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
		-- A program using the launcher and launchee API links and loads
		-- against the staged library (the protocol itself needs an X
		-- server), which exports both halves.
		main = [[
			test -e "$ROOT/usr/lib/libstartup-notification-1.so.0"
			cat > sn-test.c <<'EOF'
#define SN_API_NOT_YET_FROZEN
#include <libsn/sn.h>
int main(int argc, char **argv) {
	if (argc > 1) {
		SnDisplay *d = sn_display_new(NULL, NULL, NULL);
		SnLauncheeContext *c = sn_launchee_context_new(d, 0, argv[1]);
		sn_launchee_context_complete(c);
	}
	return 0;
}
EOF
			cc -o sn-test sn-test.c -I"$SRC" -L"$ROOT/usr/lib" -l:libstartup-notification-1.so.0 \
				$(pkg-config --cflags --libs x11 xcb)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./sn-test
			nm -D --defined-only "$ROOT/usr/lib/libstartup-notification-1.so.0" | grep -q ' sn_launcher_context_initiate$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/startup-notification-1.0/libsn/sn.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libstartup-notification-1.0)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
