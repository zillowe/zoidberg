local version = ZOI.VERSION or "1.18.6"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with the libglnx and
-- variant-schema-compiler subprojects in it); the hash matches Alpine
-- Linux's APKBUILD (sha512). The tarball is not signed (Arch Linux builds
-- the signed git tag, which needs a checkout).
local sha512 =
	"ceecfb3a3a7ec4decb43b0058d9c5499cc61f7d59eb782c77be6ac1f7ef1a6d6de0468ceea4652f7d5a3273f241863f6405961d398d1348a09a2435e808e8fd1"

-- Flatpak, as Arch Linux builds it: the system's bwrap (@core/bubblewrap)
-- and xdg-dbus-proxy (@main/xdg-dbus-proxy) instead of the bundled copies,
-- no SELinux module (its helper runs unconfined), the system helper (polkit), dconf, libsystemd,
-- parental controls (libmalcontent, @main/malcontent), zstd, seccomp, Xauth,
-- the Wayland security-context protocol, the introspection data, the
-- manual pages, the DocBook and gtk-doc documentation, and Arch Linux's
-- additions (files/, patches/; their BLAKE2 sums match Arch Linux's):
-- - the flatpak system helper's account locked in its sysusers file
--   (patches/0001),
-- - /etc/profile.d/flatpak-bindir.sh, which adds the exported application
--   commands to PATH,
-- - the Flathub remote, offered in /usr/share/flatpak/remotes.d (added to
--   a Flatpak installation when it is first used, as on Arch Linux).
-- Upstream's tests are not built: they run bwrap sandboxes inside the build
-- sandbox, and Arch Linux skips them ("broken and gets stuck in our
-- containers") even with its checkdepends (socat, valgrind) installed.
-- test() adds a remote to a staged per-user installation instead. Split as
-- Arch Linux splits it (Arch's package names in brackets): main [flatpak],
-- dev (headers, .so link, pkg-config file and GIR; Arch keeps them in
-- flatpak) and docs [flatpak-docs].

-- First build: while true, the build goes without @main/malcontent (no
-- parental controls checks, -Dmalcontent=disabled): malcontent's user
-- interface (its application list) builds against this package, a cycle
-- among packages never published before.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "flatpak",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Linux application sandboxing and distribution framework",
	website = "https://flatpak.org",
	git = "https://github.com/flatpak/flatpak",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexander Larsson and the Flatpak contributors",
		website = "https://flatpak.org",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "flatpak", "flatpak-bisect", "flatpak-coredumpctl" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libflatpak.so" },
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
			libs = { "libflatpak.so.0" },
			commands = { "flatpak" },
			hints = { dnf = "flatpak", pacman = "flatpak", apt = "flatpak" },
		},
	},
	tags = { "c", "sandbox", "container", "desktop", "package-manager", "flatpak" },
	sources = {
		{
			url = "https://github.com/flatpak/flatpak/releases/download/" .. version .. "/flatpak-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
		{ path = "patches/0001-Lock-user-account.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/bubblewrap",
					"zoi:@core/curl",
					-- The manual pages and the DocBook manual.
					"zoi:@core/docbook/xml",
					"zoi:@core/docbook/xsl",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gpgme",
					"zoi:@core/gtk-doc",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libarchive",
					"zoi:@core/libcap",
					"zoi:@core/libseccomp",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/python",
					"zoi:@core/python/packaging",
					"zoi:@core/systemd",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xmlto",
					"zoi:@core/xorg/libxau:dev",
					"zoi:@core/zstd",
					"zoi:@main/appstream:dev",
					"zoi:@main/dconf:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/ostree:dev",
					-- variant-schema-compiler.
					"zoi:@main/python/pyparsing",
					"zoi:@main/xdg-dbus-proxy",
					full_build_only("zoi:@main/malcontent:dev"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/bubblewrap",
					"zoi:@core/curl",
					"zoi:@core/dbus",
					"zoi:@core/fuse3",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gpgme",
					"zoi:@core/json-glib",
					"zoi:@core/libarchive",
					"zoi:@core/libcap",
					"zoi:@core/libseccomp",
					"zoi:@core/libxml2",
					"zoi:@core/polkit",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libxau",
					"zoi:@core/zstd",
					"zoi:@main/appstream",
					"zoi:@main/dconf",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/ostree",
					-- flatpak-bisect and flatpak-coredumpctl.
					"zoi:@main/python/pygobject",
					"zoi:@main/xdg-dbus-proxy",
					"zoi:@main/xdg-desktop-portal",
					"zoi:@main/xdg-utils",
					full_build_only("zoi:@main/malcontent:libmalcontent"),
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/flatpak",
					"zoi:@main/ostree:dev",
					-- Its .pc files require these.
					"zoi:@core/json-glib:dev",
					"zoi:@core/xorg/libxau:dev",
					"zoi:@main/dconf:dev",
					full_build_only("zoi:@main/malcontent:dev"),
				},
			},
			docs = {},
		},
	},
})

local src = "flatpak-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libflatpak.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/doc", "usr/share/gtk-doc" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && patch -Np1 -i ../0001-Lock-user-account.patch]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dselinux_module=disabled",
			"-Dsystem_bubblewrap=bwrap",
			"-Dsystem_dbus_proxy=xdg-dbus-proxy",
			"-Ddconf=enabled",
			first_build and "-Dmalcontent=disabled" or "-Dmalcontent=enabled",
			"-Dsystemd=enabled",
			"-Dsystem_helper=enabled",
			"-Dwayland_security_context=enabled",
			"-Dgir=enabled",
			"-Dgtkdoc=enabled",
			"-Ddocbook_docs=enabled",
			"-Dman=enabled",
			"-Dtests=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
		-- As Arch Linux: exported application commands on PATH, and the
		-- Flathub remote.
		sh.run([[
			install -Dm644 "$PKGLUADIR/files/flatpak-bindir.sh" "$ROOT/etc/profile.d/flatpak-bindir.sh"
			install -Dm644 "$PKGLUADIR/files/flathub.flatpakrepo" \
				"$ROOT/usr/share/flatpak/remotes.d/flathub.flatpakrepo"
		]])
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
		-- The staged flatpak, with the Flathub remote added to a per-user
		-- installation in the build directory (no network needed).
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			flatpak="$ROOT/usr/bin/flatpak"
			"$flatpak" --version | grep -F "$VER"
			export FLATPAK_USER_DIR="$PWD/flatpak-user"
			"$flatpak" --user remote-add --if-not-exists flathub \
				"$ROOT/usr/share/flatpak/remotes.d/flathub.flatpakrepo"
			"$flatpak" --user remotes --columns=name | grep -qx flathub
			grep -q '^u! flatpak ' "$ROOT/usr/lib/sysusers.d/flatpak.conf"
			readelf -d "$ROOT/usr/lib/libflatpak.so.0" | grep -q 'libostree-1'
			# Only the command uses AppStream, not the library.
			readelf -d "$flatpak" | grep -q 'libappstream'
			# The parental controls checks.
			readelf -d "$ROOT/usr/lib/libflatpak.so.0" | grep -q 'libmalcontent-0'
			test -x "$ROOT/usr/lib/flatpak-system-helper"
			test -s "$ROOT/usr/lib/girepository-1.0/Flatpak-1.0.typelib"
			test -f "$ROOT/etc/profile.d/flatpak-bindir.sh"
			ls "$ROOT"/usr/share/man/man1/flatpak.1* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/flatpak/flatpak.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion flatpak)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Flatpak-1.0.gir"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/flatpak/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
