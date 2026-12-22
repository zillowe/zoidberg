local version = ZOI.VERSION or "0.1.13"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Fedora's
-- sources file (sha512). Arch Linux builds the git tag signed by Richard
-- Hughes (163EB50119225DB3DF8F49EA17ACBA8DFA970E17), which needs a checkout.
local sha512 =
	"87c11df6648a5058a04a5f520ed4aa5cf6f7fdacfe4866e2d7377e6b24982741773343ede79058f22a44ac40b216b6ba40556877b5aa0e76205f585b24eecc72"

-- A local caching server (fwupd shares downloaded metadata and firmware with
-- machines on the LAN through it), as Arch Linux builds it: Avahi
-- announcements, HTTPS with GnuTLS, libpassim with its GObject introspection
-- data, without the installed tests and the example file Arch also removes.
-- Split into:
--   main: passimd, passim, libpassim.so.1 and its typelib, the unit, D-Bus
--         and sysusers files
--   dev:  libpassim's headers, .so link, pkg-config file and GIR
-- The passim user comes from usr/lib/sysusers.d/passim.conf (systemd's
-- hook); the unit's StateDirectory and CacheDirectory create its data
-- directories.

metadata({
	name = "passim",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Local caching server",
	website = "https://github.com/hughsie/passim",
	git = "https://github.com/hughsie/passim",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes and the Passim contributors",
		website = "https://github.com/hughsie/passim",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "passim" },
		dev = {},
	},
	sub_provides = {
		main = { "libpassim.so" },
		dev = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/passim.conf" },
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
			libs = { "libpassim.so.1" },
			commands = { "passim" },
			hints = { dnf = "passim", pacman = "passim", apt = "passim" },
		},
	},
	tags = { "c", "daemon", "dbus", "cache", "library" },
	sources = {
		{
			url = "https://github.com/hughsie/passim/releases/download/" .. version .. "/passim-" .. version .. ".tar.xz",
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
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnutls",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@main/avahi:dev",
					"zoi:@main/libsoup3:dev",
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
					"zoi:@core/gnutls",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/systemd",
					"zoi:@main/avahi",
					"zoi:@main/libsoup3",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/passim",
				},
			},
		},
	},
})

local src = "passim-" .. version
local dev_files = { "usr/include", "usr/lib/libpassim.so", "usr/lib/pkgconfig", "usr/share/gir-1.0" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dintrospection=enabled", "-Dinstalled_tests=false" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	-- As Arch Linux: not the example file shared by default.
	files.remove({ "var/lib/passim/data/*" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then the staged files.
		main = [[
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/lib/passimd"
			test -x "$ROOT/usr/bin/passim"
			readelf -d "$ROOT/usr/lib/passimd" | grep -q 'libsoup-3.0'
			test -f "$ROOT/usr/lib/sysusers.d/passim.conf"
			test -f "$ROOT/usr/lib/systemd/system/passim.service"
			test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.Passim.conf"
			test -s "$ROOT/usr/lib/girepository-1.0/Passim-1.0.typelib"
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" passim
			test -s "$ROOT/usr/share/gir-1.0/Passim-1.0.gir"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
