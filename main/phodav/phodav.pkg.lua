local version = ZOI.VERSION or "3.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file and Gentoo's
-- Manifest (sha512). Arch Linux builds the git tag signed by Marc-André
-- Lureau, which needs a checkout.
local sha512 =
	"83dc431821762502ab44cd1d23068d5e36881aa292871770870fdc6afa1c58542a98b365bbb510b40a70f3a0af961411490d66c38ce3f98127b04ea04437c349"
local series = version:match("^(%d+%.%d+)")

-- A WebDAV server library and tools, as Arch Linux builds phodav:
-- libphodav (libsoup 3), chezdav (share a folder on the network, announced
-- with Avahi), spice-webdavd (folder sharing into SPICE guests) with its
-- systemd service, sysusers file and udev rule, their man pages (scdoc), the
-- introspection data and the API reference (gi-docgen). As Arch Linux, the
-- service reads its options from /etc/conf.d/spice-webdavd and the daemon
-- lives in /usr/bin. The litmus compliance suite is off, as in Arch Linux.
-- Split into main (the library, typelib, tools and service), dev (headers,
-- .so link, pkg-config file and GIR) and docs.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/phodav/" .. series .. "/phodav-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/phodav/" .. series .. "/phodav-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "phodav",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "WebDAV server implementation using libsoup (RFC 4918)",
	website = "https://gitlab.gnome.org/GNOME/phodav",
	git = "https://gitlab.gnome.org/GNOME/phodav",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marc-André Lureau and the phodav contributors",
		website = "https://gitlab.gnome.org/GNOME/phodav",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "chezdav", "spice-webdavd" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libphodav-3.0.so" },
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
			libs = { "libphodav-3.0.so.0" },
			hints = { dnf = "libphodav", pacman = "phodav", apt = "libphodav-3.0-0" },
		},
	},
	tags = { "c", "library", "webdav", "spice" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/scdoc",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/systemd",
					"zoi:@main/avahi",
					"zoi:@main/libsoup3",
				},
			},
			dev = {
				required = {
					"zoi:@main/libsoup3:dev",
					"zoi:@main/phodav",
				},
			},
			docs = {},
		},
	},
})

local src = "phodav-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libphodav-3.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = {
	"usr/share/doc",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			sed -i 's|/etc/sysconfig/spice-webdavd|/etc/conf.d/spice-webdavd|
				s|/usr/sbin/spice-webdavd|/usr/bin/spice-webdavd|' "$SRC/data/spice-webdavd.service"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dlitmus=disabled",
			"-Davahi=enabled",
			"-Dintrospection=enabled",
			"-Ddocs=enabled",
			"-Dfuzzing=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	sh.run([[
		install -dm755 "$ROOT/etc/conf.d"
		echo 'SPICE_WEBDAVD_EXTRA_ARGS=""' > "$ROOT/etc/conf.d/spice-webdavd"
	]])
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
		-- Upstream's tests but the spice-webdavd one (it needs a virtio port),
		-- as Arch Linux's check(), then the staged files.
		main = [[
			# GLib looks up the proxy in the settings schemas; an install hook
			# compiles them, which does not run here.
			glib-compile-schemas /usr/share/glib-2.0/schemas
			meson test -C build --print-errorlogs --exclude test-spice-webdavd
			readelf -d "$ROOT/usr/lib/libphodav-3.0.so.0" | grep -q 'libsoup-3.0'
			readelf -d "$ROOT/usr/bin/chezdav" | grep -q 'libavahi'
			test -x "$ROOT/usr/bin/spice-webdavd"
			grep -q '^ExecStart=/usr/bin/spice-webdavd' "$ROOT/usr/lib/systemd/system/spice-webdavd.service"
			grep -q 'EnvironmentFile=.*/etc/conf.d/spice-webdavd' "$ROOT/usr/lib/systemd/system/spice-webdavd.service"
			test -f "$ROOT/etc/conf.d/spice-webdavd"
			test -s "$ROOT/usr/lib/girepository-1.0/Phodav-3.0.typelib"
			test -f "$ROOT/usr/share/man/man1/chezdav.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libphodav-3.0/libphodav/phodav.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libphodav-3.0)" = "$VER"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/phodav-3.0/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
