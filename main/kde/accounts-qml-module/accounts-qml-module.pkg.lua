local version = ZOI.VERSION or "0.7+05e79eb"
local commit = "05e79ebbbf3784a87f72b7be571070125c10dfe3"
local sh = REQUIRE("sh")
local once = REQUIRE("once")
-- GitLab's archive of the commit Arch Linux builds (0.7 plus the Qt 6
-- port, never tagged); the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). Upstream signs nothing.
local sha512 =
	"439b596d130dee81d2f7e969962c75f51413ceb5ebb7807db229e593466c22d0c87e249515a233bd18c47bf1e58f5631ab30adf8849e71fa4f3d7bd29b6974de"

-- The SSO.OnlineAccounts QML module (libaccounts-qt and libsignon-qt6 for
-- QML), as Arch Linux builds it for Qt 6: without the documentation
-- (qdoc; CONFIG+=no_docs, as Alpine Linux) and without the test program
-- Arch Linux deletes after installing. KAccounts' QML pages use it.
-- Upstream's tests (against mock libraries) run in test(), as Alpine
-- Linux's check() runs them.

metadata({
	name = "accounts-qml-module",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Expose the Online Accounts API to QML applications",
	website = "https://gitlab.com/accounts-sso/accounts-qml-module",
	git = "https://gitlab.com/accounts-sso/accounts-qml-module",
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
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/qt6/qml/SSO/OnlineAccounts/qmldir" },
		hints = { dnf = "accounts-qml-module", pacman = "accounts-qml-module" },
	},
	tags = { "qt", "qt6", "qml", "accounts" },
	sources = {
		{
			url = "https://gitlab.com/accounts-sso/accounts-qml-module/-/archive/"
				.. commit
				.. "/accounts-qml-module-"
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
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/libaccounts-qt:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/signond:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/libaccounts-qt",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			"zoi:@main/kde/signond",
		},
	},
})

local src = "accounts-qml-module-" .. commit

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			qmake6 PREFIX=/usr LIBDIR=/usr/lib CONFIG+=no_docs
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run(
		[[
		# Installing runs qmlplugindump on the module (plugin.qmltypes).
		QT_QPA_PLATFORM=offscreen make -C "$SRC" INSTALL_ROOT="$ROOT" install
		test -s "$ROOT/usr/lib/qt6/qml/SSO/OnlineAccounts/plugin.qmltypes"
		# The test program (as Arch Linux).
		rm -rf "$ROOT/usr/bin"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, run as its check target does but with
	-- dbus-run-session (dbus-test-runner is not packaged) and without a
	-- display, then the staged module.
	sh.run(
		[[
		(
			cd "$SRC/tests"
			LD_LIBRARY_PATH=mock QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 \
				timeout 120 dbus-run-session -- ./tst_plugin
		)
		d="$ROOT/usr/lib/qt6/qml/SSO/OnlineAccounts"
		grep -q '^module SSO.OnlineAccounts' "$d/qmldir"
		readelf -d "$d/libAccounts.so" | grep -q 'libaccounts-qt6'
		readelf -d "$d/libAccounts.so" | grep -q 'libsignon-qt6'
		test ! -e "$ROOT/usr/bin"
		test ! -e "$ROOT/usr/share/doc"
	]],
		{ SRC = src }
	)
	return true
end
