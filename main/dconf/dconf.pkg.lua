local version = ZOI.VERSION or "51.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). GNOME publishes no signature for it
-- (Arch Linux builds the git tag, unsigned).
local sha512 =
	"729783063b561316d690fa38d9fb4d1df766fca1d30795ef45446e3407f7f3da3aa993c40d26df5464647643a28ea67653c6c2cbecfde79f3a5e79d83d7c8950"
local series = version:match("^(%d+)")

-- The GSettings backend of GNOME (and of GTK programs elsewhere), as Arch
-- Linux builds it: libdconf, the GIO settings module, the D-Bus service and
-- user unit, the dconf program with its manual pages and bash completion,
-- the Vala API and the API reference (gtk-doc), with upstream's tests.
-- Arch Linux's pacman hook is a Zoi hook (hooks/): the system databases in
-- /etc/dconf/db are rebuilt when packages change their keyfile directories.
-- The GIO module cache is refreshed by @core/glib2's hook.
-- Split into main (the library, the GIO module, the service and dconf),
-- dev (headers, .so link, pkg-config file and vapi) and docs (the API
-- reference).

metadata({
	name = "dconf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Low-level configuration system (the GSettings backend)",
	website = "https://gitlab.gnome.org/GNOME/dconf",
	git = "https://gitlab.gnome.org/GNOME/dconf",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ryan Lortie and the dconf contributors",
		website = "https://gitlab.gnome.org/GNOME/dconf",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dconf" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libdconf.so" },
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
			libs = { "libdconf.so.1" },
			commands = { "dconf" },
			hints = { dnf = "dconf", pacman = "dconf", apt = "dconf-cli" },
		},
	},
	tags = { "c", "library", "configuration", "gsettings", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/dconf/" .. series .. "/dconf-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/dconf/" .. series .. "/dconf-" .. version .. ".tar.xz",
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
					"zoi:@core/bash-completion",
					"zoi:@core/dbus",
					-- The manual pages.
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gtk-doc",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/vala",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/dconf",
				},
			},
			docs = {},
		},
	},
})

local src = "dconf-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libdconf.so",
	"usr/lib/pkgconfig",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dgtk_doc=true",
			"-Dman=true",
			"-Dbash_completion=true",
			"-Dvapi=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/gtk-doc" })
		-- Keeps /etc/dconf/db when packages that put files there are
		-- removed (Arch Linux).
		sh.run([[install -Dm644 /dev/null "$ROOT/etc/dconf/db/.placeholder"]])
		zcp("${pkgluadir}/hooks/dconf-update.hook.yaml", "${pkgstore}/hooks/dconf-update.hook.yaml")
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/gtk-doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then dconf compiles a
		-- system database from a keyfile directory and reads a key back
		-- from it.
		main = [[
			meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libdconf.so.1"
			test -f "$ROOT/usr/lib/gio/modules/libdconfsettings.so"
			test -x "$ROOT/usr/lib/dconf-service"
			test -f "$ROOT/usr/share/dbus-1/services/ca.desrt.dconf.service"
			ls "$ROOT"/usr/share/man/man1/dconf.1* >/dev/null
			mkdir -p dconf-test/zoi.d
			printf '[org/zoi/test]\nanswer=42\n' > dconf-test/zoi.d/00-test
			"$ROOT/usr/bin/dconf" compile dconf-test/zoi dconf-test/zoi.d
			test -s dconf-test/zoi
			printf 'file-db:%s\n' "$PWD/dconf-test/zoi" > dconf-test/profile
			test "$(DCONF_PROFILE="$PWD/dconf-test/profile" "$ROOT/usr/bin/dconf" read /org/zoi/test/answer)" = 42
		]],
		dev = [[
			test -f "$ROOT/usr/include/dconf/dconf.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion dconf)" = "$VER"
			test -f "$ROOT/usr/share/vala/vapi/dconf.vapi"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/dconf/index.html"]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
