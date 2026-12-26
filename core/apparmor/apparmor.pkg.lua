local version = ZOI.VERSION or "5.0.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the v5.0.2 tag, which upstream signs and publishes the
-- signature for in its GitLab package registry (Arch Linux builds the signed
-- git tag). The hash matches Gentoo's Manifest.
local sha512 =
	"a0f3f7df108a10cada3872bc3bd89f5f7c3d4585eab1672f235122b2194617d86b3484e9a965a87286995c274aa81df5ca62a0df8e07ea19fda2e4eda8443493"
-- The AppArmor Development Team's signing key, one of the two Arch Linux
-- lists (the other, John Johansen's, signs the tags).
local signing_key = "3ECDCBA5FB34D254961CC53F6689E64E3D3664BB"

-- Built as Arch Linux builds it: libapparmor with its Python, Perl and Ruby
-- bindings, the binutils (aa-enabled, aa-exec, aa-status, ...), the policy
-- parser, the init scripts and apparmor.service, the base profiles, the
-- Python utilities, pam_apparmor, mod_apparmor (Apache's module, with
-- main/apache's apxs) and the Vim syntax file, everything in /usr/bin;
-- upstream's SWIG 4.5 fix that Arch cherry-picks is patches/0001.
-- Differences from Arch:
-- - Split into sub-packages, as Alpine Linux splits it:
--     main:     apparmor_parser, the binutils, aa-teardown, the init
--               helpers in /usr/lib/apparmor, apparmor.service and
--               /etc/apparmor/parser.conf
--     profiles: /etc/apparmor.d (abi, abstractions, tunables and the base
--               profiles) and the extra profiles in /usr/share
--     utils:    the Python utilities (aa-genprof, aa-logprof, aa-complain,
--               aa-enforce, aa-notify, ...), their apparmor Python module,
--               configuration and easyprof templates, and the Vim syntax
--     libs:     libapparmor
--     dev:      its headers, .so link, pkg-config file and manual pages
--     python:   the LibAppArmor Python bindings (the utilities need them)
--     perl:     the LibAppArmor Perl bindings
--     ruby:     the LibAppArmor Ruby bindings
--     pam:      pam_apparmor (change_hat on login)
--     apache:   mod_apparmor (change_hat for Apache requests)
-- - Upstream's tests run as Arch runs them: the binutils' with
--   core/perl/locale-gettext, the utilities' (pyflakes linting off, as
--   Arch) with aa-notify's notify2, PyGObject, psutil, SQLite and Tk.
-- - Optional, as in Arch Linux: aa-notify's desktop notifications
--   (notify2, PyGObject), its process and database lookups (psutil,
--   SQLite) and its Tk prompts; and python-legacy-cgi for the utilities'
--   crash report formatting (cgitb, removed from Python 3.13; without it
--   they fall back to a plain traceback).
-- - apparmor.service is enabled on first install (Arch leaves it to the
--   user), and main bundles a Zoi hook, apparmor-reload, that reloads the
--   profiles after a transaction changes them (Arch has no such hook).

metadata({
	name = "apparmor",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Mandatory Access Control (MAC) using the Linux Security Module (LSM) framework",
	website = "https://apparmor.net/",
	git = "https://gitlab.com/apparmor/apparmor",
	-- As Arch Linux: the parser, utilities and profiles are GPL-2.0-only,
	-- libapparmor is LGPL-2.1-only, pam_apparmor LGPL-2.0-only (see its
	-- COPYING).
	license = "GPL-2.0-only AND LGPL-2.0-only AND LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The AppArmor Development Team",
		website = "https://apparmor.net/",
	},
	sub_packages = { "main", "profiles", "utils", "libs", "dev", "python", "perl", "ruby", "pam", "apache" },
	main_subs = { "main", "profiles", "utils" },
	sub_bins = {
		main = {
			"aa-enabled",
			"aa-exec",
			"aa-features-abi",
			"aa-load",
			"aa-status",
			"aa-teardown",
			"apparmor_parser",
		},
		profiles = {},
		utils = {
			"aa-audit",
			"aa-autodep",
			"aa-cleanprof",
			"aa-complain",
			"aa-decode",
			"aa-disable",
			"aa-easyprof",
			"aa-enforce",
			"aa-genprof",
			"aa-logprof",
			"aa-mergeprof",
			"aa-notify",
			"aa-remove-unknown",
			"aa-show-usage",
			"aa-unconfined",
		},
		libs = {},
		dev = {},
		python = {},
		perl = {},
		ruby = {},
		pam = {},
		apache = {},
	},
	sub_provides = {
		main = {},
		profiles = {},
		utils = {},
		libs = { "libapparmor.so" },
		dev = {},
		python = {},
		perl = {},
		ruby = {},
		pam = {},
		apache = {},
	},
	-- As Arch Linux, the configuration in /etc/apparmor is kept on
	-- upgrades; so are the profiles a local administrator edits, through
	-- /etc/apparmor.d/local and tunables.
	sub_backup = {
		main = { "${usrroot}/etc/apparmor/parser.conf" },
		profiles = {
			"${usrroot}/etc/apparmor.d/tunables/global",
			"${usrroot}/etc/apparmor.d/tunables/home",
			"${usrroot}/etc/apparmor.d/tunables/alias",
		},
		utils = {
			"${usrroot}/etc/apparmor/easyprof.conf",
			"${usrroot}/etc/apparmor/logprof.conf",
			"${usrroot}/etc/apparmor/notify.conf",
			"${usrroot}/etc/apparmor/severity.db",
		},
		libs = {},
		dev = {},
		python = {},
		perl = {},
		ruby = {},
		pam = {},
		apache = {},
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
			commands = { "apparmor_parser" },
			hints = { dnf = "apparmor-parser", pacman = "apparmor", apt = "apparmor" },
		},
		utils = {
			commands = { "aa-genprof" },
			hints = { pacman = "apparmor", apt = "apparmor-utils" },
		},
		libs = {
			libs = { "libapparmor.so.1" },
			hints = { dnf = "libapparmor", pacman = "apparmor", apt = "libapparmor1" },
		},
	},
	tags = { "c", "security", "lsm", "mac", "linux" },
	sources = {
		{
			url = "https://gitlab.com/apparmor/apparmor/-/archive/v" .. version .. "/apparmor-v" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = "https://gitlab.com/api/v4/projects/4484878/packages/generic/signatures/" .. version .. "/apparmor-v" .. version .. ".tar.bz2.asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/autoconf-archive",
					"zoi:@core/automake",
					"zoi:@core/bison",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libtool",
					"zoi:@core/libxcrypt",
					"zoi:@core/linux/api-headers",
					"zoi:@core/make",
					"zoi:@core/pam",
					-- pod2man and the Perl bindings.
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/ruby",
					"zoi:@core/swig",
					-- libapparmor's tests.
					"zoi:@core/dejagnu",
					-- the binutils' tests.
					"zoi:@core/perl/locale-gettext",
					-- mod_apparmor (apxs).
					"zoi:@main/apache:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/apparmor:libs",
					-- The init helpers in /usr/lib/apparmor.
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
				-- The profiles need this package, so they come with main_subs: Zoi
				-- before 1.40 installs no circle, not even a recommended one.
			},
			profiles = {
				required = {
					"zoi:@core/apparmor",
				},
			},
			utils = {
				required = {
					"zoi:@core/apparmor",
					"zoi:@core/apparmor:python",
					"zoi:@core/bash",
					"zoi:@core/python",
				},
				optional = {
					"zoi:@core/audit:for the audit log aa-logprof and aa-notify read",
					"zoi:@core/python/legacy-cgi:for the utilities' crash reports (cgitb)",
					"zoi:@core/python/notify2:for aa-notify's desktop notifications",
					"zoi:@core/python/psutil:for aa-notify",
					"zoi:@core/sqlite:for aa-notify",
					"zoi:@core/tk:for aa-notify's prompts",
					"zoi:@main/python/pygobject:for aa-notify's desktop notifications",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/apparmor:libs",
				},
			},
			python = {
				required = {
					"zoi:@core/apparmor:libs",
					"zoi:@core/glibc",
					"zoi:@core/python",
				},
			},
			perl = {
				required = {
					"zoi:@core/apparmor:libs",
					"zoi:@core/glibc",
					"zoi:@core/perl",
				},
			},
			ruby = {
				required = {
					"zoi:@core/apparmor:libs",
					"zoi:@core/glibc",
					"zoi:@core/ruby",
				},
			},
			pam = {
				required = {
					"zoi:@core/apparmor:libs",
					"zoi:@core/glibc",
					"zoi:@core/pam",
				},
			},
			apache = {
				required = {
					"zoi:@core/apparmor:libs",
					"zoi:@core/glibc",
					"zoi:@main/apache",
				},
			},
		},
	},
	-- The utilities' tests (aa-notify's imports), as Arch's checkdepends.
	-- Test dependencies only: notify2 and PyGObject lead to D-Bus, which
	-- links libapparmor.
	test = {
		required = {
			"zoi:@core/python/notify2",
			"zoi:@core/python/psutil",
			"zoi:@core/sqlite",
			"zoi:@core/tk",
			"zoi:@main/python/pygobject",
		},
	},
})

-- AppArmor is Parlex's MAC and is enforced by default (the kernel has it in
-- CONFIG_LSM), so apparmor.service, which loads the profiles at boot, is
-- enabled and started when main is first installed. It does nothing on a
-- kernel without AppArmor (ConditionSecurity=apparmor).
service({
	units = {
		systemd = { "apparmor.service" },
	},
	run_at_load = true,
})

local src = "apparmor-v" .. version

-- Every make run gets these: pod2man and friends from perl's core_perl
-- script directory (not on PATH), Python 3, and the Arch Linux toolchain
-- workaround for -Werror=format-security in the parser.
local env = [[
	export MAKEFLAGS="${MAKEFLAGS:-} POD2MAN=/usr/bin/core_perl/pod2man POD2HTML=/usr/bin/core_perl/pod2html PODCHECKER=/usr/bin/core_perl/podchecker PROVE=/usr/bin/core_perl/prove"
	export PATH="$PATH:/usr/bin/core_perl"
	export CXXFLAGS="${CXXFLAGS:-} -Wno-error=format-security"
	export PYTHON=python3 PYTHON_VERSION=3 PYTHON_VERSIONS=python3
]]

-- Each sub-package's files but main's (relative to the staged root).
local parts = {
	profiles = {
		"etc/apparmor.d",
		"usr/share/apparmor/extra-profiles",
	},
	utils = {
		"etc/apparmor/default_unconfined.template",
		"etc/apparmor/easyprof.conf",
		"etc/apparmor/logprof.conf",
		"etc/apparmor/notify.conf",
		"etc/apparmor/severity.db",
		"usr/bin/aa-audit",
		"usr/bin/aa-autodep",
		"usr/bin/aa-cleanprof",
		"usr/bin/aa-complain",
		"usr/bin/aa-decode",
		"usr/bin/aa-disable",
		"usr/bin/aa-easyprof",
		"usr/bin/aa-enforce",
		"usr/bin/aa-genprof",
		"usr/bin/aa-logprof",
		"usr/bin/aa-mergeprof",
		"usr/bin/aa-notify",
		"usr/bin/aa-remove-unknown",
		"usr/bin/aa-show-usage",
		"usr/bin/aa-unconfined",
		"usr/lib/python3*/site-packages/apparmor*",
		"usr/share/apparmor/easyprof",
		"usr/share/locale/*/LC_MESSAGES/apparmor-utils.mo",
		"usr/share/man/man5/apparmor.vim.5",
		"usr/share/man/man5/logprof.conf.5",
		"usr/share/man/man8/aa-audit.8",
		"usr/share/man/man8/aa-autodep.8",
		"usr/share/man/man8/aa-cleanprof.8",
		"usr/share/man/man8/aa-complain.8",
		"usr/share/man/man8/aa-decode.8",
		"usr/share/man/man8/aa-disable.8",
		"usr/share/man/man8/aa-easyprof.8",
		"usr/share/man/man8/aa-enforce.8",
		"usr/share/man/man8/aa-genprof.8",
		"usr/share/man/man8/aa-logprof.8",
		"usr/share/man/man8/aa-mergeprof.8",
		"usr/share/man/man8/aa-notify.8",
		"usr/share/man/man8/aa-remove-unknown.8",
		"usr/share/man/man8/aa-show-usage.8",
		"usr/share/man/man8/aa-unconfined.8",
		"usr/share/vim",
	},
	libs = { "usr/lib/libapparmor.so.*" },
	dev = {
		"usr/include",
		"usr/lib/libapparmor.so",
		"usr/lib/pkgconfig",
		"usr/share/man/man2/aa_*",
		"usr/share/man/man3/aa_*",
	},
	python = {
		"usr/lib/python3*/site-packages/LibAppArmor*",
		"usr/lib/python3*/site-packages/_LibAppArmor*",
		"usr/lib/python3*/site-packages/__pycache__/LibAppArmor*",
	},
	perl = { "usr/lib/perl5" },
	ruby = { "usr/lib/ruby" },
	pam = { "usr/lib/security" },
	apache = { "usr/lib/httpd", "usr/share/man/man8/mod_apparmor.8" },
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/0001-swig-4.5.patch"
			cd libraries/libapparmor
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			env .. [[
			cd "$SRC"
			(
				cd libraries/libapparmor
				./configure --prefix=/usr --sbindir=/usr/bin \
					--with-perl --with-python --with-ruby
				make -j"$(nproc)"
			)
			make -C binutils -j"$(nproc)"
			make -C parser -j"$(nproc)"
			make -C profiles
			make -C utils
			make -C changehat/pam_apparmor
			make -C changehat/mod_apparmor
			make -C utils/vim
			cd ..
			# As Arch Linux: the tests run in a copy, as some of them leave
			# Python bytecode behind in the tree that is installed.
			rm -rf apparmor-test
			cp -a "$SRC" apparmor-test
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole as Arch Linux installs it, once, as the Ruby bindings
	-- cannot be installed twice; then each sub-package keeps its files.
	once.run("installed", function()
		sh.run(
			env .. [[
			ROOT="$PWD/apparmor-installed"
			rm -rf "$ROOT"
			mkdir "$ROOT"
			cd "$SRC"
			make -C libraries/libapparmor DESTDIR="$ROOT" install
			make -C changehat/pam_apparmor DESTDIR="$ROOT/usr" install
			make -C changehat/mod_apparmor DESTDIR="$ROOT" install
			make -C binutils DESTDIR="$ROOT" SBINDIR="$ROOT/usr/bin" USR_SBINDIR="$ROOT/usr/bin" install
			make -C init -j1 DESTDIR="$ROOT" SBINDIR="$ROOT/usr/bin" USR_SBINDIR="$ROOT/usr/bin" \
				APPARMOR_BIN_PREFIX="$ROOT/usr/lib/apparmor" install install-systemd
			make -C parser -j1 DESTDIR="$ROOT" SBINDIR="$ROOT/usr/bin" USR_SBINDIR="$ROOT/usr/bin" install
			make -C profiles DESTDIR="$ROOT" install
			make -C utils DESTDIR="$ROOT" SBINDIR="$ROOT/usr/bin" USR_SBINDIR="$ROOT/usr/bin" \
				BINDIR="$ROOT/usr/bin" VIM_INSTALL_PATH="$ROOT/usr/share/vim/vimfiles/syntax" install
			find "$ROOT/usr/lib" -name '*.la' -delete
			# As Arch Linux: the Perl library stripped like the others, no empty
			# core_perl directory, and the Ruby bindings in vendor_ruby.
			find "$ROOT/usr/lib/perl5" -type f -name '*.so' -exec chmod 755 {} +
			rm -rf "$ROOT"/usr/lib/perl5/*/core_perl
			mv "$ROOT/usr/lib/ruby/site_ruby" "$ROOT/usr/lib/ruby/vendor_ruby"
		]],
			{ SRC = src }
		)
	end)
	sh.run([[cp -a apparmor-installed/. "$ROOT"/]])
	if parts[sub] then
		files.keep(parts[sub])
	else
		local others = {}
		for _, paths in pairs(parts) do
			for _, path in ipairs(paths) do
				table.insert(others, path)
			end
		end
		files.remove(others)
		-- Reloads the profiles after a transaction changes them (any
		-- package's, under /etc/apparmor.d or /usr/share/apparmor).
		zcp("${pkgluadir}/hooks/apparmor-reload.hook.yaml", "${pkgstore}/hooks/apparmor-reload.hook.yaml")
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/parser/COPYING.GPL")
	zlicense(src .. "/libraries/libapparmor/COPYING.LGPL")
	zlicense(src .. "/changehat/pam_apparmor/COPYING", "COPYING.pam_apparmor")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests in the copy, as Arch Linux runs them (once):
		-- libapparmor, the binutils, the parser, the profiles against the
		-- parser, and the utilities (without pyflakes' linting, as Arch).
		main = env .. [[
			cd apparmor-test
			make -C libraries/libapparmor check
			make -C binutils check
			make -C parser check
			make -C profiles check-abstractions.d
			make -C profiles check-parser
			# aa-notify needs tkinter, which @core/python has since revision 3.
			if ! python3 -c 'import tkinter'; then
				echo "no tkinter: aa-notify is not tested"
				rm utils/test/test-aa-notify.py
			fi
			make PYFLAKES=/usr/bin/true -C utils check
			cd ..
			# libapparmor is in :libs.
			LD_LIBRARY_PATH="$SRC/libraries/libapparmor/src/.libs" \
				"$ROOT/usr/bin/apparmor_parser" --version | grep -F "$VER"
			test -f "$ROOT/usr/lib/systemd/system/apparmor.service"
			test -x "$ROOT/usr/lib/apparmor/apparmor.systemd"
			grep -q '^ExecReload=' "$ROOT/usr/lib/systemd/system/apparmor.service"
		]],
		-- The base profiles were checked against the parser above.
		profiles = [[
			test -f "$ROOT/etc/apparmor.d/abi/4.0"
			test -d "$ROOT/etc/apparmor.d/abstractions"
			test -d "$ROOT/etc/apparmor.d/tunables"
		]],
		-- The apparmor module loads, with the LibAppArmor bindings built
		-- in the source tree.
		utils = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			ext="$(find "$SRC/libraries/libapparmor/swig/python/build" -name '_LibAppArmor*.so' | head -n1)"
			test -n "$ext"
			LD_LIBRARY_PATH="$SRC/libraries/libapparmor/src/.libs" \
				PYTHONPATH="$site:$(dirname "$ext")" \
				python3 -c 'import apparmor.aa, apparmor.logparser'
			test -f "$ROOT/usr/share/vim/vimfiles/syntax/apparmor.vim"
		]],
		libs = [[ls "$ROOT"/usr/lib/libapparmor.so.1* >/dev/null]],
		dev = [[
			test -f "$ROOT/usr/include/sys/apparmor.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libapparmor
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$SRC/libraries/libapparmor/src/.libs" PYTHONPATH="$site" python3 -c '
import LibAppArmor
r = LibAppArmor.parse_record("type=AVC msg=audit(1322614912.304:857): apparmor=\"DENIED\" operation=\"open\" profile=\"/bin/zoi\" name=\"/etc/shadow\" pid=7 comm=\"zoi\" requested_mask=\"r\" denied_mask=\"r\" fsuid=0 ouid=0")
assert r.profile == "/bin/zoi", r.profile
'
		]],
		perl = [[find "$ROOT/usr/lib/perl5" -name 'LibAppArmor.pm' | grep -q .]],
		ruby = [[find "$ROOT/usr/lib/ruby/vendor_ruby" -name 'LibAppArmor*.so' | grep -q .]],
		pam = [[test -f "$ROOT/usr/lib/security/pam_apparmor.so"]],
		apache = [[
			test -f "$ROOT/usr/lib/httpd/modules/mod_apparmor.so"
			readelf -d "$ROOT/usr/lib/httpd/modules/mod_apparmor.so" | grep -q 'libapparmor'
			test -f "$ROOT/usr/share/man/man8/mod_apparmor.8"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
