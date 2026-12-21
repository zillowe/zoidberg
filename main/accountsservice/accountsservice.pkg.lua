local version = ZOI.VERSION or "26.27.3"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- GitLab's archive of the tag (upstream publishes no release tarball and
-- signs nothing; Arch Linux builds the git tag). The hash matches Alpine
-- Linux's APKBUILD (sha512).
local sha512 =
	"7d498bd50f249eaefd811a9c8c528aa66fdfa14722a73b845873bf8325f9109ccad11c24d96ad721c3544508db34d56dfc29e36c173797c19ad5571dd202a522"

-- The D-Bus service for querying and changing user accounts (used by GDM,
-- GNOME Settings, KDE's user manager and the lock screens), as Arch Linux
-- builds it: wheel as the administrators' group, the DocBook manual of the
-- D-Bus API, the gtk-doc reference of libaccountsservice, its GObject
-- introspection data and Vala API. Split into:
--   main: accounts-daemon, libaccountsservice.so.0, its typelib, the unit,
--         D-Bus and polkit files
--   dev:  its headers, libaccountsservice.so, pkg-config file, GIR and Vala
--         API
--   docs: the API reference and the D-Bus API manual
-- Not carried over from Arch Linux: its pacman hook restarting the daemon,
-- and the tests, which need python-dbusmock and PyGObject (Arch's patch only
-- drops a test). The daemon keeps its state in /var/lib/AccountsService,
-- which the unit's StateDirectory creates.

metadata({
	name = "accountsservice",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "D-Bus interface for user account query and manipulation",
	website = "https://gitlab.freedesktop.org/accountsservice/accountsservice",
	git = "https://gitlab.freedesktop.org/accountsservice/accountsservice",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The AccountsService developers",
		website = "https://gitlab.freedesktop.org/accountsservice/accountsservice",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libaccountsservice.so" },
		dev = {},
		docs = {},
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
			libs = { "libaccountsservice.so.0" },
			hints = { dnf = "accountsservice-libs", pacman = "accountsservice", apt = "libaccountsservice0" },
		},
	},
	tags = { "c", "daemon", "dbus", "library", "users" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/accountsservice/accountsservice/-/archive/"
				.. version
				.. "/accountsservice-"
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
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/json-c",
					"zoi:@core/libxcrypt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/shadow",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/vala",
					-- The D-Bus API manual (xmlto).
					"zoi:@core/xmlto",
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
					"zoi:@core/json-c",
					"zoi:@core/libxcrypt",
					"zoi:@core/polkit",
					-- useradd, usermod and the other tools the daemon runs.
					"zoi:@core/shadow",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/accountsservice",
				},
			},
			docs = {},
		},
	},
})

local src = "accountsservice-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libaccountsservice.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/gtk-doc", "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dadmin_group=wheel",
			"-Ddocbook=true",
			"-Dgtk_doc=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	-- As Arch Linux: the directory for extension interfaces.
	sh.run([[install -d "$ROOT/usr/share/accountsservice/interfaces"]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -x "$ROOT/usr/lib/accounts-daemon"
			test -e "$ROOT/usr/lib/libaccountsservice.so.0"
			test -f "$ROOT/usr/lib/systemd/system/accounts-daemon.service"
			test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.Accounts.conf"
			test -f "$ROOT/usr/share/polkit-1/actions/org.freedesktop.accounts.policy"
			test -s "$ROOT/usr/lib/girepository-1.0/AccountsService-1.0.typelib"
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" accountsservice
			test -s "$ROOT/usr/share/gir-1.0/AccountsService-1.0.gir"
			test -f "$ROOT/usr/share/vala/vapi/accountsservice.vapi"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/libaccountsservice"]],
	}
	sh.run(checks[sub])
	return true
end
