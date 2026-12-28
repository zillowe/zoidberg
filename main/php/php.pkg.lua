local version = ZOI.VERSION or "8.6.1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball, checked against its signature with the key of the 8.6
-- release manager Joe Ferguson, from php.net's keyring. The hashes are the
-- ones php.net (SHA256) and Fedora's sources file (SHA512) list.
local sha256 = "0f10e14e6ba8727db99623ec63f71db63f7057bb64553b6da5b6332673cb95dd"
local sha512 =
	"e40e467eed283025a5e945e02c9a33482cf59efe2e42d212118cdd7d3e6763972b8582e087fdb771f05ce3d9ab908331d114308bc759393e9c6f6b7fa90866c4"
local signing_keys = { "5CFF17B64DC1C244F5D0EAC3E43535E2EB19010E" }

-- PHP, built and split as Arch Linux does: not thread-safe, the system's
-- PCRE2 and gd, Argon2 passwords, and nearly every extension as a module.
-- php.ini lists the modules; only curl and zip are enabled, the others are
-- enabled there or in /etc/php/conf.d. Arch's patches (patches/) make the
-- Apache module build against a server with a threaded MPM, put PHP-FPM's
-- socket and PID file in /run/php-fpm and its log in the journal, and list
-- the modules in php.ini. The Apache module is not thread-safe, so httpd
-- has to use mpm_prefork with it; PHP-FPM works with every MPM. Without LTO,
-- as Arch: it cannot keep the interpreter's global registers.
--   main:   the php and phar commands, php.ini and the other modules
--   dev:    the headers, php-config and phpize, for building extensions
--   cgi:    php-cgi
--   apache: the Apache module
--   fpm:    PHP-FPM, the FastCGI process manager, with its service
--   embed:  libphp.so, PHP as a library
--   phpdbg: the debugger
--   dblib, enchant, gd, odbc, pgsql, snmp, sodium, sqlite, tidy, xsl: the
--   modules that need further libraries

metadata({
	name = "php",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
	},
	description = "General-purpose scripting language that is especially suited to web development",
	website = "https://www.php.net/",
	git = "https://github.com/php/php-src",
	-- Since 8.6 the PHP license is the BSD-3-Clause; the others are those of
	-- the bundled libraries and TSRM, as Fedora lists them.
	license = "BSD-3-Clause AND BSD-2-Clause AND MIT AND Apache-1.0 AND Apache-2.0 AND NCSA AND BSL-1.0 AND PostgreSQL AND LGPL-2.1-only AND OLDAP-2.8 AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The PHP Group",
		website = "https://www.php.net/",
	},
	sub_packages = {
		"main",
		"dev",
		"cgi",
		"apache",
		"fpm",
		"embed",
		"phpdbg",
		"dblib",
		"enchant",
		"gd",
		"odbc",
		"pgsql",
		"snmp",
		"sodium",
		"sqlite",
		"tidy",
		"xsl",
	},
	main_subs = { "main" },
	sub_bins = {
		main = { "php", "phar" },
		dev = { "php-config", "phpize" },
		cgi = { "php-cgi" },
		apache = {},
		fpm = { "php-fpm" },
		embed = {},
		phpdbg = { "phpdbg" },
		dblib = {},
		enchant = {},
		gd = {},
		odbc = {},
		pgsql = {},
		snmp = {},
		sodium = {},
		sqlite = {},
		tidy = {},
		xsl = {},
	},
	sub_provides = {
		main = {},
		dev = {},
		cgi = {},
		apache = {},
		fpm = {},
		embed = { "libphp.so" },
		phpdbg = {},
		dblib = {},
		enchant = {},
		gd = {},
		odbc = {},
		pgsql = {},
		snmp = {},
		sodium = {},
		sqlite = {},
		tidy = {},
		xsl = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/php/php.ini",
		},
		dev = {},
		cgi = {},
		apache = {
			"${usrroot}/etc/httpd/conf/extra/php_module.conf",
		},
		fpm = {
			"${usrroot}/etc/php/php-fpm.conf",
			"${usrroot}/etc/php/php-fpm.d/www.conf",
		},
		embed = {},
		phpdbg = {},
		dblib = {},
		enchant = {},
		gd = {},
		odbc = {},
		pgsql = {},
		snmp = {},
		sodium = {},
		sqlite = {},
		tidy = {},
		xsl = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
			commands = { "php" },
			hints = { dnf = "php-cli", pacman = "php", apt = "php-cli" },
		},
		fpm = {
			commands = { "php-fpm" },
			hints = { dnf = "php-fpm", pacman = "php-fpm", apt = "php-fpm" },
		},
	},
	tags = { "c", "php", "interpreter", "language", "web" },
	sources = {
		{
			url = "https://www.php.net/distributions/php-" .. version .. ".tar.xz",
			sha256 = sha256,
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl:dev",
					"zoi:@core/autoconf",
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/cyrus-sasl",
					"zoi:@core/gcc",
					-- pkg-config finds gd only with the development files of what it
					-- links to: libtiff, libwebp, libX11, libXpm, libavif, libheif, raqm.
					"zoi:@core/gd",
					"zoi:@core/gdbm",
					"zoi:@core/gmp",
					"zoi:@core/icu",
					"zoi:@core/libffi",
					"zoi:@core/libsodium",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/oniguruma",
					"zoi:@core/openldap",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/postgresql",
					"zoi:@core/readline",
					"zoi:@core/sed",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@core/unixodbc",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxpm:dev",
					"zoi:@core/zlib",
					"zoi:@main/apache:dev",
					"zoi:@main/argon2:dev",
					"zoi:@main/enchant:dev",
					"zoi:@main/freetds:dev",
					"zoi:@main/libavif:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/libraqm:dev",
					"zoi:@main/libzip:dev",
					"zoi:@main/net-snmp:dev",
					"zoi:@main/tidy:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/procps-ng",
			-- The MIBs: without them every start with the snmp module warns
			"zoi:@main/net-snmp",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/gdbm",
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/icu",
					"zoi:@core/libffi",
					"zoi:@core/libxml2",
					"zoi:@core/oniguruma",
					"zoi:@core/openldap:libs",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/readline",
					"zoi:@core/zlib",
					"zoi:@main/argon2",
					"zoi:@main/libzip",
				},
			},
			dev = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/bash",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pcre2",
					"zoi:@core/sed",
					"zoi:@main/php",
				},
			},
			cgi = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/oniguruma",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/readline",
					"zoi:@core/zlib",
					"zoi:@main/argon2",
					"zoi:@main/php",
				},
			},
			apache = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/oniguruma",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/readline",
					"zoi:@core/zlib",
					"zoi:@main/apache",
					"zoi:@main/argon2",
					"zoi:@main/php",
				},
			},
			fpm = {
				required = {
					"zoi:@core/acl:libs",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/oniguruma",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/readline",
					"zoi:@core/systemd:libs",
					"zoi:@core/zlib",
					"zoi:@main/argon2",
					"zoi:@main/php",
				},
			},
			embed = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/oniguruma",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/readline",
					"zoi:@core/zlib",
					"zoi:@main/argon2",
					"zoi:@main/php",
				},
			},
			phpdbg = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/oniguruma",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/readline",
					"zoi:@core/zlib",
					"zoi:@main/argon2",
					"zoi:@main/php",
				},
			},
			dblib = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/freetds",
					"zoi:@main/php",
				},
			},
			enchant = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/enchant",
					"zoi:@main/php",
				},
			},
			gd = {
				required = {
					"zoi:@core/gd",
					"zoi:@core/glibc",
					"zoi:@main/php",
				},
			},
			odbc = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/unixodbc",
					"zoi:@main/php",
				},
			},
			pgsql = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/postgresql:libs",
					"zoi:@main/php",
				},
			},
			snmp = {
				required = {
					"zoi:@core/glibc",
					-- The MIBs, which the module reads when PHP starts
					"zoi:@main/net-snmp",
					"zoi:@main/net-snmp:libs",
					"zoi:@main/php",
				},
			},
			sodium = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libsodium",
					"zoi:@main/php",
				},
			},
			sqlite = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/sqlite",
					"zoi:@main/php",
				},
			},
			tidy = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/php",
					"zoi:@main/tidy",
				},
			},
			xsl = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxslt",
					"zoi:@main/php",
				},
			},
		},
	},
})

service({
	units = {
		systemd = { "php-fpm.service" },
	},
})

local src = "php-" .. version
-- The modules of the sub-packages; the others are in main.
local modules = {
	dblib = { "pdo_dblib" },
	enchant = { "enchant" },
	gd = { "gd" },
	odbc = { "odbc", "pdo_odbc" },
	pgsql = { "pgsql", "pdo_pgsql" },
	snmp = { "snmp" },
	sodium = { "sodium" },
	sqlite = { "sqlite3", "pdo_sqlite" },
	tidy = { "tidy" },
	xsl = { "xsl" },
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			for p in apache php-fpm php.ini; do
				patch -Np0 -i "$PKGLUADIR/patches/$p.patch"
			done
			autoconf
			# As Arch Linux: these fail without a terminal, or with the
			# extensions built as modules.
			rm tests/output/stream_isatty_*.phpt
			rm Zend/tests/arginfo_zpp_mismatch*.phpt
		]], { SRC = src })
	end)
end

-- Configures and builds PHP in the directory `dir`, with `flags` for the
-- interfaces (SAPIs) to build.
local function compile(dir, flags)
	sh.run(
		[[
		mkdir -p "$DIR"
		cd "$DIR"
		export EXTENSION_DIR=/usr/lib/php/modules
		# There is no sendmail in the build environment to find.
		export PROG_SENDMAIL=/usr/bin/sendmail
		../"$SRC"/configure \
			--config-cache \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--sysconfdir=/etc/php \
			--localstatedir=/var \
			--mandir=/usr/share/man \
			--with-layout=GNU \
			--with-config-file-path=/etc/php \
			--with-config-file-scan-dir=/etc/php/conf.d \
			--disable-rpath \
			--enable-bcmath=shared \
			--enable-calendar=shared \
			--enable-dba=shared \
			--enable-exif=shared \
			--enable-ftp=shared \
			--enable-gd=shared \
			--enable-intl=shared \
			--enable-mbstring \
			--enable-pcntl \
			--enable-shmop=shared \
			--enable-soap=shared \
			--enable-sockets=shared \
			--enable-sysvmsg=shared \
			--enable-sysvsem=shared \
			--enable-sysvshm=shared \
			--with-bz2=shared \
			--with-curl=shared \
			--with-enchant=shared \
			--with-external-gd \
			--with-external-pcre \
			--with-ffi=shared \
			--with-gdbm \
			--with-gettext=shared \
			--with-gmp=shared \
			--with-iconv=shared \
			--with-ldap=shared \
			--with-ldap-sasl \
			--with-mhash \
			--with-mysql-sock=/run/mysqld/mysqld.sock \
			--with-mysqli=shared \
			--with-openssl \
			--with-openssl-argon2 \
			--with-password-argon2 \
			--with-pdo-dblib=shared,/usr \
			--with-pdo-mysql=shared \
			--with-pdo-odbc=shared,unixODBC,/usr \
			--with-pdo-pgsql=shared \
			--with-pdo-sqlite=shared \
			--with-pgsql=shared \
			--with-readline \
			--with-snmp=shared \
			--with-sodium=shared \
			--with-sqlite3=shared \
			--with-tidy=shared \
			--with-unixODBC=shared \
			--with-xsl=shared \
			--with-zip=shared \
			--with-zlib \
			]]
			.. sh.words(flags)
			.. [[

		make -j"$(nproc)"
	]],
		{ SRC = src, DIR = dir }
	)
end

function build()
	once.run("built", function()
		compile("build", {
			"--enable-cgi",
			"--enable-embed=shared",
			"--enable-fpm",
			"--with-fpm-acl",
			"--with-fpm-group=http",
			"--with-fpm-systemd",
			"--with-fpm-user=http",
		})
		-- PHP builds one shared interface at a time. The copies reuse the
		-- objects of the first build.
		sh.run([[
			cp -a build build-apache
			cp -a build build-phpdbg
		]])
		compile("build-apache", { "--with-apxs2" })
		compile("build-phpdbg", { "--enable-phpdbg" })
	end)
end

-- What each sub-package installs, in place of a full `make install`; the
-- module sub-packages are below.
local install = {
	main = [[
		make -C build -j1 INSTALL_ROOT="$ROOT" install-modules install-cli install-pharcmd
		rm -f "$ROOT"/usr/lib/php/modules/*.a
		for m in $SPLIT; do
			rm "$ROOT/usr/lib/php/modules/$m.so"
		done
		install -Dm644 "$SRC/php.ini-production" "$ROOT/etc/php/php.ini"
		install -d "$ROOT/etc/php/conf.d"
	]],
	dev = [[
		make -C build -j1 INSTALL_ROOT="$ROOT" install-build install-headers install-programs
	]],
	cgi = [[
		make -C build -j1 INSTALL_ROOT="$ROOT" install-cgi
	]],
	apache = [[
		install -Dm755 build-apache/libs/libphp.so "$ROOT/usr/lib/httpd/modules/libphp.so"
		install -Dm644 "$PKGLUADIR/files/php_module.conf" "$ROOT/etc/httpd/conf/extra/php_module.conf"
	]],
	fpm = [[
		make -C build -j1 INSTALL_ROOT="$ROOT" install-fpm
		# Empty /var/log and /var/run.
		rm -r "$ROOT/var"
		install -Dm644 build/sapi/fpm/php-fpm.service "$ROOT/usr/lib/systemd/system/php-fpm.service"
		install -Dm644 "$PKGLUADIR/files/php-fpm.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/php-fpm.conf"
	]],
	embed = [[
		make -C build -j1 INSTALL_ROOT="$ROOT" PHP_SAPI=embed install-sapi
		# Empty.
		rmdir "$ROOT/usr/bin"
	]],
	phpdbg = [[
		make -C build-phpdbg -j1 INSTALL_ROOT="$ROOT" install-phpdbg
		# Empty /var/log and /var/run.
		rm -r "$ROOT/var"
	]],
}

-- Every module of the sub-packages, for removing them from main.
local function split_modules()
	local all = {}
	for _, names in pairs(modules) do
		for _, name in ipairs(names) do
			table.insert(all, name)
		end
	end
	table.sort(all)
	return table.concat(all, " ")
end

function package(args)
	local sub = (args and args.sub) or "main"

	if modules[sub] then
		sh.run([[
			for m in $MODULES; do
				install -Dm755 "build/modules/$m.so" "$ROOT/usr/lib/php/modules/$m.so"
			done
		]], { MODULES = table.concat(modules[sub], " ") })
	else
		sh.run(install[sub], { SRC = src, SPLIT = split_modules() })
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/TSRM/LICENSE", "TSRM-LICENSE")
end

-- Loads every staged module into the php built for main.
local load_modules = [[
	for f in "$ROOT"/usr/lib/php/modules/*.so; do
		m="$(basename "$f" .so)"
		build/sapi/cli/php -n -d extension="$f" -r 'exit(extension_loaded($argv[1]) ? 0 : 1);' "$m" ||
			{ echo "php does not load $m" >&2; exit 1; }
	done
]]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests of the language, as Arch Linux's check(), then
		-- the staged program with every module.
		main = [[
			(
				export REPORT_EXIT_STATUS=1 NO_INTERACTION=1
				export SKIP_ONLINE_TESTS=1 SKIP_SLOW_TESTS=1 SKIP_IO_CAPTURE_TESTS=1 SKIP_PERF_SENSITIVE=1
				export TEST_PHP_ARGS="-q --no-progress -g FAIL,BORK,LEAK -j$(nproc)"
				make -C build test TESTS="tests Zend"
			)
			php="$ROOT/usr/bin/php"
			test "$("$php" -n -r 'echo PHP_VERSION;')" = "$VER"
			"$php" -n -r 'echo ini_get("sendmail_path");' | grep -q '^/usr/bin/sendmail'
			"$php" -n -r 'exit(password_verify("x", password_hash("x", PASSWORD_ARGON2ID)) ? 0 : 1);'
			grep -qx 'extension_dir = "/usr/lib/php/modules/"' "$ROOT/etc/php/php.ini"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/php/modules/gd.so"
		]] .. load_modules,
		dev = [[
			test -f "$ROOT/usr/include/php/main/php.h"
			test -f "$ROOT/usr/include/php/sapi/embed/php_embed.h"
			test -f "$ROOT/usr/lib/php/build/phpize.m4"
			test -x "$ROOT/usr/bin/phpize"
			test "$("$ROOT/usr/bin/php-config" --version)" = "$VER"
			test "$("$ROOT/usr/bin/php-config" --extension-dir)" = /usr/lib/php/modules
		]],
		cgi = [[
			"$ROOT/usr/bin/php-cgi" -n -v | grep -qF "PHP $VER (cgi-fcgi)"
		]],
		-- httpd loads the staged module.
		apache = [[
			cat > php-httpd.conf <<EOF
ServerName localhost
ErrorLog $PWD/php-httpd.log
LoadModule mpm_prefork_module /usr/lib/httpd/modules/mod_mpm_prefork.so
LoadModule unixd_module /usr/lib/httpd/modules/mod_unixd.so
LoadModule dir_module /usr/lib/httpd/modules/mod_dir.so
LoadModule php_module $ROOT/usr/lib/httpd/modules/libphp.so
Include $ROOT/etc/httpd/conf/extra/php_module.conf
EOF
			httpd -t -f "$PWD/php-httpd.conf"
		]],
		-- The staged configuration is valid, with a user every build
		-- environment has.
		fpm = [[
			"$ROOT/usr/bin/php-fpm" -n -v | grep -qF "PHP $VER (fpm-fcgi)"
			sed -e "s#^include=.*#include=$PWD/fpm-www.conf#" "$ROOT/etc/php/php-fpm.conf" > fpm.conf
			sed -e 's/^user = http$/user = nobody/' -e '/^group = /d' -e '/^listen\.\(owner\|group\) = /d' \
				"$ROOT/etc/php/php-fpm.d/www.conf" > fpm-www.conf
			"$ROOT/usr/bin/php-fpm" -n -t -y "$PWD/fpm.conf"
			grep -qx 'listen = /run/php-fpm/php-fpm.sock' "$ROOT/etc/php/php-fpm.d/www.conf"
			grep -qx 'ExecStart=/usr/bin/php-fpm --nodaemonize --fpm-config /etc/php/php-fpm.conf' \
				"$ROOT/usr/lib/systemd/system/php-fpm.service"
			test -f "$ROOT/usr/lib/tmpfiles.d/php-fpm.conf"
		]],
		embed = [[
			nm -D --defined-only "$ROOT/usr/lib/libphp.so" | grep -q ' php_embed_init$'
		]],
		phpdbg = [[
			"$ROOT/usr/bin/phpdbg" -n -V 2>&1 | grep -qF "$VER"
		]],
	}
	sh.run(checks[sub] or load_modules, { VER = version })
	return true
end
