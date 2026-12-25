local version = ZOI.VERSION or "2.4.72"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The ASF's release tarball; the hash matches Fedora's sources file
-- (sha512, httpd), and the tarball is checked against its signature with
-- the key of Eric Covener, who signed this release (listed by Arch Linux).
local sha512 = "c5f9e8b7e6c3c7ea79125ded7c6b45398fa55193d417266be71dbf5309622a6198e3412e4d83c3a2a72b474bf4e16b4e29fa7e9753406bde845873a45f0502a7"
local signing_keys = { "65B2D44FE74BD5E3DE3AC3F082781DE46D5954FA" }

-- The Apache HTTP Server, as Arch Linux builds its apache package: httpd
-- with every module built shared (--enable-mods-shared=all, the three MPMs
-- shared), including SSL (OpenSSL), HTTP/2 (nghttp2), Brotli and deflate
-- compression, the caches, proxies (HTTP, HTTP/2, FTP, CONNECT, FastCGI,
-- uWSGI), WebDAV, LDAP authentication, Lua (mod_lua), mod_md (ACME through
-- curl and jansson), mod_proxy_html/xml2enc (libxml2), CGI, suexec and the
-- systemd notify integration, in Arch Linux's file layout (files/arch.layout:
-- /etc/httpd, modules in /usr/lib/httpd/modules, /srv/http), with Arch's
-- systemd unit, hardening drop-in, tmpfiles entry and logrotate rule
-- (files/), the default configuration enabling Arch's modules and includes
-- plus conf.d drop-ins, running as the http user (from
-- usr/lib/sysusers.d), apxs and the build files for modules, and without
-- the bundled HTML manual (as Arch). gnome-user-share runs a per-user httpd
-- for WebDAV sharing. test() checks the staged server and its modules.
--   main: the server, modules, tools, configuration and units
--   dev:  headers, apxs and the module build files

metadata({
	name = "apache",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A high performance Unix-based HTTP server",
	website = "https://httpd.apache.org/",
	git = "https://github.com/apache/httpd",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Apache Software Foundation",
		website = "https://httpd.apache.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "httpd", "apachectl", "htpasswd", "htdigest", "ab", "rotatelogs" },
		dev = { "apxs" },
	},
	sub_provides = {
		main = {},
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
			commands = { "httpd", "apachectl" },
			hints = { dnf = "httpd", pacman = "apache", apt = "apache2" },
		},
	},
	tags = { "c", "http", "server", "daemon", "webdav" },
	sources = {
		{
			url = {
				"https://archive.apache.org/dist/httpd/httpd-" .. version .. ".tar.bz2",
				"https://downloads.apache.org/httpd/httpd-" .. version .. ".tar.bz2",
			},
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
					"zoi:@core/brotli:dev",
					"zoi:@core/curl",
					"zoi:@core/db",
					"zoi:@core/gcc",
					"zoi:@core/jansson",
					"zoi:@core/libnghttp2",
					"zoi:@core/libxcrypt",
					"zoi:@core/libxml2",
					"zoi:@core/lua",
					"zoi:@core/make",
					"zoi:@core/openldap",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/sed",
					"zoi:@core/systemd",
					"zoi:@core/zlib",
					"zoi:@main/apr-util:dev",
					"zoi:@main/apr:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libnghttp2",
					"zoi:@core/libxcrypt",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/zlib",
					"zoi:@main/apr",
					"zoi:@main/apr-util",
				},
				optional = {
					-- mod_brotli
					"zoi:@core/brotli:libs",
					-- mod_md
					"zoi:@core/curl",
					"zoi:@core/jansson",
					-- mod_proxy_html, mod_xml2enc
					"zoi:@core/libxml2",
					"zoi:@core/logrotate",
					-- mod_lua
					"zoi:@core/lua",
					-- apxs, dbmmanage
					"zoi:@core/perl",
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/perl",
					"zoi:@main/apache",
					"zoi:@main/apr-util:dev",
					"zoi:@main/apr:dev",
				},
			},
		},
	},
})

service({
	units = {
		systemd = { "httpd.service" },
	},
})

local src = "httpd-" .. version
local dev_files = {
	"usr/bin/apxs",
	"usr/include",
	"usr/lib/httpd/build",
	"usr/share/man/man1/apxs.1*",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			sed -e 's#User daemon#User http#' \
				-e 's#Group daemon#Group http#' \
				-i docs/conf/httpd.conf.in
			cat "$PKGLUADIR/files/arch.layout" >> config.layout
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[
			cd "$SRC"
			./configure \
				--sbindir=/usr/bin \
				--enable-authnz-fcgi \
				--enable-authnz-ldap \
				--enable-brotli \
				--enable-cache \
				--enable-cern-meta \
				--enable-cgi \
				--enable-cgid \
				--enable-dbd \
				--enable-deflate \
				--enable-disk-cache \
				--enable-file-cache \
				--enable-http2 \
				--enable-ident \
				--enable-imagemap \
				--enable-layout=Arch \
				--enable-ldap \
				--enable-lua \
				--enable-md \
				--enable-mem-cache \
				--enable-mods-shared=all \
				--enable-modules=all \
				--enable-mpms-shared=all \
				--enable-proxy \
				--enable-proxy-connect \
				--enable-proxy-ftp \
				--enable-proxy-http \
				--enable-proxy-http2 \
				--enable-so \
				--enable-ssl \
				--enable-suexec \
				--enable-systemd=static \
				--enable-xml2enc \
				--with-apr=/usr/bin/apr-1-config \
				--with-apr-util=/usr/bin/apu-1-config \
				--with-pcre2 \
				--with-ssl \
				--with-suexec-bin=/usr/bin/suexec \
				--with-suexec-caller=http \
				--with-suexec-docroot=/srv/http \
				--with-suexec-gidmin=99 \
				--with-suexec-logfile=/var/log/httpd/suexec.log \
				--with-suexec-uidmin=99
		]], { SRC = src })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	-- As Arch Linux: its units, drop-in, tmpfiles entry and logrotate rule,
	-- the modules link, the modules and includes it enables, conf.d
	-- drop-ins, no manual, original configuration copies, /srv or /run;
	-- the http user.
	sh.run([[
		d="$PKGLUADIR/files"
		install -Dm644 "$d/httpd.logrotate" "$ROOT/etc/logrotate.d/httpd"
		install -Dm644 "$d/apache.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/apache.conf"
		install -Dm644 "$d/httpd.service" "$ROOT/usr/lib/systemd/system/httpd.service"
		install -Dm644 "$d/hardening.conf" "$ROOT/etc/systemd/system/httpd.service.d/hardening.conf"
		ln -fs /usr/lib/httpd/modules "$ROOT/etc/httpd/modules"
		sed -e 's#/usr/lib/httpd/modules/#modules/#' \
			-e 's|#\(LoadModule negotiation_module \)|\1|' \
			-e 's|#\(LoadModule include_module \)|\1|' \
			-e 's|#\(LoadModule userdir_module \)|\1|' \
			-e 's|#\(LoadModule slotmem_shm_module \)|\1|' \
			-e 's|#\(Include conf/extra/httpd-multilang-errordoc.conf\)|\1|' \
			-e 's|#\(Include conf/extra/httpd-autoindex.conf\)|\1|' \
			-e 's|#\(Include conf/extra/httpd-languages.conf\)|\1|' \
			-e 's|#\(Include conf/extra/httpd-userdir.conf\)|\1|' \
			-e 's|#\(Include conf/extra/httpd-default.conf\)|\1|' \
			-e 's|#\(Include conf/extra/httpd-mpm.conf\)|\1|' \
			-i "$ROOT/etc/httpd/conf/httpd.conf"
		install -d "$ROOT/etc/httpd/conf/conf.d"
		echo "IncludeOptional conf/conf.d/*.conf" >> "$ROOT/etc/httpd/conf/httpd.conf"
		rm -rf "$ROOT/usr/share/httpd/manual" "$ROOT/etc/httpd/conf/original" "$ROOT/srv" "$ROOT/run"
		install -Dm644 /dev/stdin "$ROOT/usr/lib/sysusers.d/apache.conf" <<'EOF'
u http - "HTTP server" /srv/http
EOF
	]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged server parses its default configuration, and the
		-- modules gnome-user-share loads are there.
		main = [[
			test -x "$ROOT/usr/bin/httpd"
			"$ROOT/usr/bin/httpd" -v | grep -qF "Apache/$VER"
			for m in dav dav_fs auth_digest authn_file authz_user ssl http2 \
				mpm_event mpm_prefork md lua proxy_html brotli; do
				test -e "$ROOT/usr/lib/httpd/modules/mod_$m.so"
			done
			grep -q '^User http' "$ROOT/etc/httpd/conf/httpd.conf"
			test -f "$ROOT/usr/lib/systemd/system/httpd.service"
			readelf -d "$ROOT/usr/bin/httpd" | grep -q 'libaprutil-1'
		]],
		dev = [[
			test -f "$ROOT/usr/include/httpd/httpd.h"
			test -x "$ROOT/usr/bin/apxs"
			test -f "$ROOT/usr/lib/httpd/build/config_vars.mk"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
