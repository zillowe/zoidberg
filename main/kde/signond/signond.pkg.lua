local version = ZOI.VERSION or "8.61+c8ad982"
local commit = "c8ad98249af541514ff7a81634d3295e712f1a39"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the commit Arch Linux builds (8.61 plus the Qt 6
-- port, never tagged); the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). Upstream signs nothing.
local sha512 =
	"25c55bb0046ac04d363969e2cd07464dab8c5aa91d0314c4297e7fb2961b4d6e72305cae6e3bc094fe5993ef5393df4eaee08c91b0a720df1d769a25e0f28e49"

-- The accounts-sso single sign-on daemon, as Arch Linux builds it (qmake,
-- Qt 6): signond and signonpluginprocess with their D-Bus services and
-- /etc/signond.conf, libsignon-qt6, the plugin and extension libraries,
-- and the password plugin (with upstream's example and test plugins,
-- which Arch Linux ships too). Upstream's tests are broken (Alpine Linux
-- does not run them; Arch Linux builds but never runs them), so they are
-- not built; the documentation (Doxygen and Graphviz, which Arch Linux
-- deletes after building it) is not included either.
--   main: the daemon, libraries, plugins and D-Bus services
--   dev:  the headers, .so links, pkg-config files and CMake package

metadata({
	name = "signond",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A D-Bus service which performs user authentication on behalf of its clients",
	website = "https://gitlab.com/accounts-sso/signond",
	git = "https://gitlab.com/accounts-sso/signond",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The accounts-sso contributors",
		website = "https://gitlab.com/accounts-sso",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "signond", "signonpluginprocess" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libsignon-extension.so",
			"libsignon-plugins-common.so",
			"libsignon-plugins.so",
			"libsignon-qt6.so",
		},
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
			libs = { "libsignon-qt6.so.1" },
			commands = { "signond" },
			hints = { dnf = "signon", pacman = "signond" },
		},
	},
	tags = { "qt", "qt6", "accounts", "authentication", "dbus", "daemon" },
	sources = {
		{
			url = "https://gitlab.com/accounts-sso/signond/-/archive/"
				.. commit
				.. "/signond-"
				.. commit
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
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6/base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/signond",
				},
			},
		},
	},
})

local src = "signond-" .. commit
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libsignon-*.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			sed -i 's|^SUBDIRS   = lib src server tests$|SUBDIRS   = lib src server|' "$SRC/signon.pro"
			# Each library has its own, too.
			find "$SRC" -name '*.pro' -exec sed -i '/include( *doc\/doc.pri *)/d' {} +
			grep -q '^SUBDIRS   = lib src server$' "$SRC/signon.pro"
			! grep -rq --include='*.pro' 'doc\.pri' "$SRC"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			qmake6 PREFIX=/usr LIBDIR=/usr/lib
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		make -C "$SRC" INSTALL_ROOT="$ROOT" install
		# The example plugin's source, as Arch Linux.
		rm -r "$ROOT/usr/share/doc"
	]],
		{ SRC = src }
	)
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
		main = [[
			for l in signon-qt6 signon-plugins signon-plugins-common signon-extension; do
				test -e "$ROOT/usr/lib/lib$l.so.1"
			done
			readelf -d "$ROOT/usr/lib/libsignon-qt6.so.1" | grep -q 'libQt6DBus'
			test -x "$ROOT/usr/bin/signond"
			test -x "$ROOT/usr/bin/signonpluginprocess"
			test -f "$ROOT/usr/lib/signon/libpasswordplugin.so"
			test -f "$ROOT/etc/signond.conf"
			grep -q '/usr/bin/signond' "$ROOT/usr/share/dbus-1/services/com.google.code.AccountsSSO.SingleSignOn.service"
			test ! -e "$ROOT/usr/share/doc"
		]],
		dev = [[
			test -f "$ROOT/usr/include/signon-qt6/SignOn/Identity"
			test -f "$ROOT/usr/include/signon-plugins/SignOn/AuthPluginInterface"
			test -f "$ROOT/usr/lib/cmake/SignOnQt6/SignOnQt6Config.cmake"
			for p in libsignon-qt6 signon-plugins signon-plugins-common signond SignOnExtension; do
				pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists "$p"
			done
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
