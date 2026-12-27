local version = ZOI.VERSION or "0.64"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream (now on Codeberg) publishes no release tarball there, so this is
-- Codeberg's archive of the libuser-0.64 tag, as Alpine Linux builds it; the
-- hash matches Alpine's APKBUILD. Upstream signs nothing. The archive
-- unpacks into libuser/.
local sha512 =
	"76fb8a0b2b0adf94f0d2a965cab28556277532a073f570c105e3b91d03c59806dfe45506e1723e9411ab7805a0e8137da21adb7c4afec55a9f6c10be600ba377"

-- Arch Linux has no libuser (it is in the AUR). Built as Alpine Linux
-- builds it: the library with its files and shadow modules, the l* account
-- tools (in /usr/bin) and the Python bindings, without the LDAP and SASL
-- modules and the gtk-doc API reference (Fedora builds those too). The tag
-- archive has no configure script, so autogen.sh generates it. Fedora's
-- test patch (patches/) makes the tests hash passwords with crypt_r, the
-- crypt module Python 3.13 removed, so upstream's whole suite runs (the
-- LDAP tests are only built with the LDAP module).
--   main:   libuser, its modules, the tools and /etc/libuser.conf
--   python: the libuser Python module (Alpine's py3-libuser)

metadata({
	name = "libuser",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Standardized interface for manipulating user and group accounts",
	website = "https://codeberg.org/libuser/libuser",
	git = "https://codeberg.org/libuser/libuser",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Red Hat, Inc. and the libuser contributors",
		website = "https://codeberg.org/libuser/libuser",
	},
	sub_packages = { "main", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"lchage",
			"lchfn",
			"lchsh",
			"lgroupadd",
			"lgroupdel",
			"lgroupmod",
			"lid",
			"lnewusers",
			"lpasswd",
			"luseradd",
			"luserdel",
			"lusermod",
		},
		python = {},
	},
	sub_provides = {
		main = { "libuser.so" },
		python = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/libuser.conf" },
		python = {},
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
			libs = { "libuser.so.1" },
			hints = { dnf = "libuser", apt = "libuser1" },
		},
		python = {
			hints = { dnf = "python3-libuser", apt = "python3-libuser" },
		},
	},
	tags = { "c", "library", "accounts", "users" },
	sources = {
		{
			url = "https://codeberg.org/libuser/libuser/archive/libuser-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/bison",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- gtkdocize, which autogen.sh runs (no API reference is
					-- built).
					"zoi:@core/gtk-doc",
					"zoi:@core/libselinux",
					"zoi:@core/libtool",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/popt",
					"zoi:@core/python",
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
					"zoi:@core/libselinux",
					"zoi:@core/libxcrypt",
					"zoi:@core/pam",
					"zoi:@core/popt",
				},
			},
			python = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libuser",
					"zoi:@core/python",
				},
			},
		},
	},
	test = {
		required = {
			-- files_test and default_pw_test check password hashes with it.
			"zoi:@core/python/crypt-r",
		},
	},
})

local src = "libuser"

function prepare()
	-- Fedora's crypt_r test patch; then, as Alpine Linux, the build system
	-- generated, and the docs directory (the gtk-doc API reference only)
	-- left out of the build.
	once.run("prepared", function()
		sh.run([[
			cd libuser
			patch -Np1 -i "$PKGLUADIR/patches/0001-tests-use-crypt_r-with-Python-3.13.patch"
			sed -i 's/^SUBDIRS = po docs$/SUBDIRS = po/' Makefile.am
			grep -q '^SUBDIRS = po$' Makefile.am
			NOCONFIGURE=1 sh ./autogen.sh
		]])
	end)
end

function build()
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--sbindir=/usr/bin",
		"--disable-static",
		"--disable-rpath",
		"--disable-gtk-doc",
		"--without-ldap",
		"--without-sasl",
		"--with-selinux",
		"--without-audit",
		"--with-python",
		"PYTHON=python3",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package(args)
	local sub = (args and args.sub) or "main"
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "python" then
		files.keep({ "usr/lib/python3*" })
	else
		files.remove({ "usr/lib/python3*" })
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, as Fedora runs them (files_test with crypt_r).
		main = [[
			make -C "$SRC" -j"$(nproc)" check || { cat "$SRC/test-suite.log"; exit 1; }
			test -f "$ROOT/usr/lib/libuser/libuser_files.so"
			test -f "$ROOT/usr/lib/libuser/libuser_shadow.so"
			test -f "$ROOT/etc/libuser.conf"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libuser
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$SRC/lib/.libs" PYTHONPATH="$site" python3 -c '
import libuser
assert hasattr(libuser, "admin")
'
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
