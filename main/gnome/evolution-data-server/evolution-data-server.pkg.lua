local version = ZOI.VERSION or "3.62.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"77c4ff0b11f85ba4dbb6efc05076b293bf04fcbd220d298dd0c20a17fc12e900653e9aa5ffab5ce71223f5b6a82b7214cb01c391b260651d9a37c5674e850675"
local series = version:match("^(%d+%.%d+)")

-- GNOME's contacts, calendar, tasks and mail data services (Evolution,
-- GNOME Calendar, Contacts, the shell's calendar), built as Arch Linux's
-- evolution-data-server pkgbase with CMake: the address book, calendar
-- and Camel mail libraries and their D-Bus factories and backends
-- (CalDAV, CardDAV, WebDAV, Google, Microsoft 365, LDAP, weather), GNOME
-- Online Accounts, Kerberos, phone number matching (libphonenumber), the
-- GTK 3 and GTK 4 UI libraries with WebKitGTK for the built-in OAuth 2
-- sign-in, systemd user units, introspection data, the Vala API and the API
-- references (gtk-doc and gi-docgen), and sound in evolution-alarm-notify
-- (@core/libcanberra:gtk3); Berkeley DB off as in Arch.
-- Upstream's tests run in test() as Arch Linux runs them.
-- Differences from Arch Linux:
-- - libphonenumber is used without Boost: @main/libphonenumber is built
--   with -DUSE_BOOST=OFF (as Arch Linux's), so EDS's CMake check for it
--   (which links Boost.Thread) is pointed at libstdc++ and the
--   I18N_PHONENUMBERS_USE_BOOST define dropped, to match the library
--   rather than link Boost.Thread for nothing (Arch Linux links it).
-- - The sendmail path is /usr/bin/sendmail (Zoidberg's merged /usr/bin),
--   found by Arch Linux through its postfix build dependency.
-- Split as Arch Linux's pkgbase, with the development files apart:
--   main: the libraries, factories, backends, Camel providers, typelibs,
--         GSettings schemas, units and translations
--   ui4:  libedataserverui4-1.0 and its typelib (Arch's libedataserverui4)
--   dev:  headers, .so links, pkg-config files, GIRs and vapis
--   docs: the API references (Arch's evolution-data-server-docs)

metadata({
	name = "evolution-data-server",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Unified contacts, tasks and calendar backend",
	website = "https://gitlab.gnome.org/GNOME/evolution/-/wikis/home",
	git = "https://gitlab.gnome.org/GNOME/evolution-data-server",
	license = "LGPL-2.0-only AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Milan Crha and the Evolution contributors",
		website = "https://gitlab.gnome.org/GNOME/evolution-data-server",
	},
	sub_packages = { "main", "ui4", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		ui4 = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = {
			"libcamel-1.2.so",
			"libebackend-1.2.so",
			"libebook-1.2.so",
			"libebook-contacts-1.2.so",
			"libecal-2.0.so",
			"libedata-book-1.2.so",
			"libedata-cal-2.0.so",
			"libedataserver-1.2.so",
			"libedataserverui-1.2.so",
		},
		ui4 = { "libedataserverui4-1.0.so" },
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
			hints = {
				dnf = "evolution-data-server",
				pacman = "evolution-data-server",
				apt = "evolution-data-server",
			},
		},
	},
	tags = { "c", "daemon", "library", "calendar", "contacts", "mail", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/evolution-data-server/"
					.. series
					.. "/evolution-data-server-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/evolution-data-server/"
					.. series
					.. "/evolution-data-server-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gperf",
					"zoi:@core/gtk-doc",
					"zoi:@core/icu",
					"zoi:@core/json-glib:dev",
					"zoi:@core/krb5",
					"zoi:@core/libcanberra",
					"zoi:@core/libcanberra:gtk3",
					"zoi:@core/libical:dev",
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@core/ninja",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openldap",
					"zoi:@core/openldap:libs",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@core/util-linux:libs",
					"zoi:@core/vala",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/gnome-online-accounts:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libgweather-4:dev",
					"zoi:@main/gnome/webkitgtk:dev",
					"zoi:@main/gnome/webkitgtk:gtk3-dev",
					"zoi:@main/libphonenumber:dev",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/pango:dev",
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
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/icu",
					"zoi:@core/json-glib",
					"zoi:@core/krb5",
					"zoi:@core/libcanberra",
					"zoi:@core/libcanberra:gtk3",
					"zoi:@core/libical",
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openldap:libs",
					"zoi:@core/perl",
					"zoi:@core/sqlite",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
					"zoi:@main/cairo",
					"zoi:@main/dconf",
					"zoi:@main/gnome/gnome-online-accounts:libgoa",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libgweather-4",
					"zoi:@main/gnome/webkitgtk:gtk3",
					"zoi:@main/libphonenumber",
					"zoi:@main/libsoup3",
					"zoi:@main/pango",
				},
			},
			ui4 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libical",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@main/gnome/evolution-data-server",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/webkitgtk",
					"zoi:@main/libsoup3",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/libical:dev",
					"zoi:@main/gnome/evolution-data-server",
					"zoi:@main/gnome/evolution-data-server:ui4",
					"zoi:@main/libsoup3:dev",
					-- Its .pc files require these.
					"zoi:@core/json-glib:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "evolution-data-server-" .. version
local ui4_files = {
	"usr/lib/libedataserverui4-1.0.so.*",
	"usr/lib/girepository-1.0/EDataServerUI4-1.0.typelib",
}
local dev_files = {
	"usr/include",
	"usr/lib/lib*.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/doc", "usr/share/gtk-doc" }

function prepare()
	once.run("prepared", function()
		-- libphonenumber is built without Boost: its CMake check links
		-- libstdc++ instead of Boost.Thread.
		sh.run(
			[[sed -i 's/foreach(lib boost_thread-mt boost_thread)/foreach(lib stdc++)/' \
				"$SRC/cmake/modules/FindPhonenumber.cmake"
			grep -q 'foreach(lib stdc++)' "$SRC/cmake/modules/FindPhonenumber.cmake"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			SENDMAIL_PATH=/usr/bin/sendmail cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_BUILD_TYPE=None \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DLIBEXEC_INSTALL_DIR=/usr/lib \
				-DSYSCONF_INSTALL_DIR=/etc \
				-DENABLE_GTK_DOC=ON \
				-DENABLE_GI_DOCGEN=ON \
				-DENABLE_INTROSPECTION=ON \
				-DENABLE_VALA_BINDINGS=ON \
				-DENABLE_CANBERRA=ON \
				-DWITH_LIBDB=OFF \
				-DWITH_PHONENUMBER=ON \
				-DPHONENUMBER_DEFINITIONS=
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	if sub == "main" then
		files.remove(ui4_files)
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "ui4" then
		files.keep(ui4_files)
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
		-- Upstream's tests, as Arch Linux runs them; then the staged
		-- libraries (the contacts library linking libphonenumber), source
		-- registry and units.
		main = [[
			# An install hook makes the locales, which does not run here: the
			# address book tests set en_US.UTF-8 and sort contacts by it.
			localedef -i en_US -f UTF-8 en_US.UTF-8
			(cd build && ctest --force-new-ctest-process --output-on-failure)
			ls "$ROOT"/usr/lib/libedataserver-1.2.so.* >/dev/null
			readelf -d "$(ls "$ROOT"/usr/lib/libebook-contacts-1.2.so.* | head -1)" | grep -q 'libphonenumber'
			ls "$ROOT"/usr/lib/libedataserverui-1.2.so.* >/dev/null
			test -x "$ROOT/usr/lib/evolution-source-registry"
			test -f "$ROOT/usr/lib/systemd/user/evolution-source-registry.service"
			notify="$(find "$ROOT/usr/lib" -name evolution-alarm-notify -type f | head -1)"
			readelf -d "$notify" | grep -q 'libcanberra-gtk3'
			test -s "$ROOT/usr/lib/girepository-1.0/EDataServer-1.2.typelib"
		]],
		ui4 = [[
			ls "$ROOT"/usr/lib/libedataserverui4-1.0.so.* >/dev/null
			test -s "$ROOT/usr/lib/girepository-1.0/EDataServerUI4-1.0.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/evolution-data-server/libedataserver/libedataserver.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libedataserver-1.2)" = "$VER"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
